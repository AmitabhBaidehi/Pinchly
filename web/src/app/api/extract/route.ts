import { NextResponse } from 'next/server';
import * as cheerio from 'cheerio';
import { requireAuthenticatedUser } from '@/lib/auth-server';
import {
  detectPlatform,
  extractYouTubeVideoId,
  isBlockedHost,
  isValidWebUrl,
  normalizeUrl,
} from '@/lib/url-utils';
import type { ExtractedContent } from '@/lib/types';

const MAX_BYTES = 2 * 1024 * 1024; // 2 MB cap matching SafeHttpClientFactory
const FETCH_TIMEOUT_MS = 15_000;

async function safeFetchText(
  urlString: string,
  customUserAgent?: string
): Promise<{ text: string; finalUrl: string }> {
  const parsed = new URL(urlString);
  if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
    throw new Error('Only HTTP and HTTPS URLs are permitted.');
  }
  if (isBlockedHost(parsed.hostname)) {
    throw new Error('Private or local network URLs are blocked.');
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), FETCH_TIMEOUT_MS);

  try {
    const res = await fetch(urlString, {
      signal: controller.signal,
      redirect: 'follow',
      headers: {
        'User-Agent':
          customUserAgent ||
          'Mozilla/5.0 (compatible; PinchlyWeb/1.0; +https://github.com/AmitabhBaidehi/Pinchly)',
        Accept: 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'en-US,en;q=0.9,hi;q=0.8',
      },
    });

    const finalParsed = new URL(res.url);
    if (isBlockedHost(finalParsed.hostname)) {
      throw new Error('Redirect to private or local network host blocked.');
    }

    const lenHeader = res.headers.get('content-length');
    if (lenHeader && Number(lenHeader) > MAX_BYTES) {
      throw new Error('Response exceeds 2 MB cap.');
    }

    const raw = await res.text();
    if (raw.length > MAX_BYTES) {
      return { text: raw.slice(0, MAX_BYTES), finalUrl: res.url };
    }
    return { text: raw, finalUrl: res.url };
  } finally {
    clearTimeout(timer);
  }
}

function decodeXmlEntities(str: string): string {
  return str
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/\s+/g, ' ')
    .trim();
}

async function extractYouTube(url: string, videoId: string): Promise<ExtractedContent> {
  const warnings: string[] = [];
  let title = `YouTube Video (${videoId})`;
  let author: string | undefined;
  let description: string | undefined;
  let transcriptText: string | undefined;
  let thumbnailUrl = `https://i.ytimg.com/vi/${videoId}/hqdefault.jpg`;

  try {
    const oembedRes = await fetch(
      `https://www.youtube.com/oembed?url=${encodeURIComponent(
        `https://www.youtube.com/watch?v=${videoId}`
      )}&format=json`
    );
    if (oembedRes.ok) {
      const oembed = (await oembedRes.json()) as {
        title?: string;
        author_name?: string;
        thumbnail_url?: string;
      };
      if (oembed.title) title = oembed.title;
      if (oembed.author_name) author = oembed.author_name;
      if (oembed.thumbnail_url) thumbnailUrl = oembed.thumbnail_url;
    }
  } catch {
    warnings.push('Could not fetch YouTube oEmbed metadata.');
  }

  try {
    const { text: html } = await safeFetchText(`https://www.youtube.com/watch?v=${videoId}`);
    const descMatch = html.match(/"shortDescription":"((?:\\.|[^"\\])*)"/);
    if (descMatch?.[1]) {
      description = JSON.parse(`"${descMatch[1]}"`) as string;
    }

    const captionsMatch = html.match(/"captionTracks":(\[.*?\])/);
    if (captionsMatch?.[1]) {
      const tracks = JSON.parse(captionsMatch[1]) as Array<{
        baseUrl?: string;
        languageCode?: string;
      }>;
      const track =
        tracks.find((t) => t.languageCode?.startsWith('en')) ||
        tracks.find((t) => t.languageCode?.startsWith('hi')) ||
        tracks[0];
      if (track?.baseUrl) {
        const capRes = await fetch(track.baseUrl);
        if (capRes.ok) {
          const xml = await capRes.text();
          const lines = [...xml.matchAll(/<text[^>]*>([\s\S]*?)<\/text>/g)].map((m) =>
            decodeXmlEntities(m[1])
          );
          const joined = lines.filter(Boolean).join(' ');
          if (joined.length > 0) transcriptText = joined.slice(0, 40_000);
        }
      }
    }
  } catch {
    warnings.push('Transcript unavailable; using video title and metadata.');
  }

  return {
    sourceUrl: url,
    canonicalUrl: normalizeUrl(url),
    platform: 'YouTube',
    title,
    author,
    description,
    transcriptText,
    thumbnailUrl,
    status: transcriptText ? 'full' : description ? 'partial' : 'metadataOnly',
    warnings,
  };
}

async function extractInstagram(
  url: string,
  canonicalUrl: string,
  sharedDescription?: string
): Promise<ExtractedContent> {
  const warnings: string[] = [];
  let title = 'Instagram Post';
  let author: string | undefined;
  let description = sharedDescription?.trim() || undefined;
  let thumbnailUrl: string | undefined;
  let bodyText: string | undefined;

  // 1. Try public embed/captioned HTML (works for many public Reels & posts without login)
  const shortcodeMatch = canonicalUrl.match(/instagram\.com\/(?:p|reel|reels|tv)\/([A-Za-z0-9_-]+)/i);
  if (shortcodeMatch?.[1]) {
    const embedUrl = `https://www.instagram.com/p/${shortcodeMatch[1]}/embed/captioned/`;
    try {
      const { text: embedHtml } = await safeFetchText(
        embedUrl,
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36'
      );
      const $e = cheerio.load(embedHtml);
      const caption = $e('.Caption').text().replace(/\s+/g, ' ').trim();
      const handle = $e('.UsernameText').first().text().trim();
      const img = $e('.EmbeddedMediaImage').attr('src') || $e('img.EmbeddedMediaImage').attr('src');

      if (handle) {
        author = handle;
        title = `Instagram by @${handle}`;
      }
      if (caption && caption.length > 5) {
        bodyText = caption;
        if (!description) description = caption.slice(0, 320);
      }
      if (img) thumbnailUrl = img;
    } catch {
      // fall through to OG fetch
    }
  }

  // 2. Fallback: fetch OG metadata with crawler User-Agent
  if (!bodyText && !thumbnailUrl) {
    try {
      const { text: ogHtml } = await safeFetchText(canonicalUrl, 'facebookexternalhit/1.1');
      const $ = cheerio.load(ogHtml);
      const ogTitle = $('meta[property="og:title"]').attr('content')?.trim();
      const ogDesc = $('meta[property="og:description"]').attr('content')?.trim();
      const ogImg = $('meta[property="og:image"]').attr('content')?.trim();

      if (ogTitle) title = ogTitle;
      if (ogDesc && !description) description = ogDesc;
      if (ogDesc && !bodyText) bodyText = ogDesc;
      if (ogImg) thumbnailUrl = ogImg;
    } catch {
      // ignore and return graceful fallback
    }
  }

  const hasContent = Boolean(bodyText || description);
  if (!hasContent) {
    warnings.push(
      'Instagram blocked automatic caption extraction (login wall). Copy the caption in Instagram and paste it below — AI will structure it perfectly!'
    );
  }

  return {
    sourceUrl: url,
    canonicalUrl,
    platform: 'Instagram',
    title,
    author,
    description,
    bodyText,
    thumbnailUrl,
    status: hasContent ? 'partial' : 'loginRequired',
    warnings,
  };
}

export async function POST(req: Request) {
  const auth = await requireAuthenticatedUser(req);
  if ('errorResponse' in auth) return auth.errorResponse;

  try {
    const body = (await req.json()) as { url?: string; sharedDescription?: string };
    const rawUrl = body.url?.trim() || '';

    if (!isValidWebUrl(rawUrl)) {
      return NextResponse.json({ error: 'Please enter a valid HTTP or HTTPS URL.' }, { status: 400 });
    }

    const canonicalUrl = normalizeUrl(rawUrl);
    const platform = detectPlatform(canonicalUrl);

    if (platform === 'YouTube') {
      const videoId = extractYouTubeVideoId(canonicalUrl);
      if (videoId) {
        const yt = await extractYouTube(canonicalUrl, videoId);
        if (body.sharedDescription && !yt.description) {
          yt.description = body.sharedDescription;
        }
        return NextResponse.json(yt);
      }
    }

    if (platform === 'Instagram') {
      const ig = await extractInstagram(rawUrl, canonicalUrl, body.sharedDescription);
      return NextResponse.json(ig);
    }

    const warnings: string[] = [];
    let extracted: ExtractedContent = {
      sourceUrl: rawUrl,
      canonicalUrl,
      platform,
      title: canonicalUrl,
      status: 'metadataOnly',
      warnings,
    };

    try {
      const { text: html, finalUrl } = await safeFetchText(canonicalUrl);
      const $ = cheerio.load(html);

      const lowerHtml = html.toLowerCase();
      const loginWall =
        platform === 'Facebook' &&
        (lowerHtml.includes('login') && lowerHtml.includes('password') && !$('meta[property="og:description"]').attr('content'));

      const title =
        $('meta[property="og:title"]').attr('content')?.trim() ||
        $('meta[name="twitter:title"]').attr('content')?.trim() ||
        $('title').text().trim() ||
        canonicalUrl;

      const description =
        $('meta[property="og:description"]').attr('content')?.trim() ||
        $('meta[name="description"]').attr('content')?.trim() ||
        body.sharedDescription?.trim() ||
        undefined;

      const thumbnailUrl =
        $('meta[property="og:image"]').attr('content')?.trim() ||
        $('meta[name="twitter:image"]').attr('content')?.trim() ||
        undefined;

      const author =
        $('meta[name="author"]').attr('content')?.trim() ||
        $('meta[property="article:author"]').attr('content')?.trim() ||
        undefined;

      // Strip boilerplate elements for clean article text
      $('script, style, nav, footer, header, aside, noscript, svg, iframe').remove();
      const container = $('article').first().length ? $('article').first() : $('main').first().length ? $('main').first() : $('body');
      const bodyText = container
        .text()
        .replace(/\s+/g, ' ')
        .trim()
        .slice(0, 35_000);

      if (loginWall) {
        warnings.push(
          `${platform} may require login. Paste the caption or text manually below for best AI notes.`
        );
      }

      extracted = {
        sourceUrl: rawUrl,
        canonicalUrl: normalizeUrl(finalUrl),
        platform,
        title,
        author,
        description,
        bodyText: bodyText.length > 120 ? bodyText : undefined,
        thumbnailUrl,
        status: loginWall
          ? 'loginRequired'
          : bodyText.length > 300
          ? 'full'
          : description
          ? 'partial'
          : 'metadataOnly',
        warnings,
      };
    } catch (err) {
      warnings.push(
        err instanceof Error ? err.message : 'Could not fetch URL directly. You can paste content manually.'
      );
      extracted = {
        sourceUrl: rawUrl,
        canonicalUrl,
        platform,
        title: platform === 'Facebook' ? 'Facebook Post' : canonicalUrl,
        description: body.sharedDescription?.trim() || undefined,
        status: 'failed',
        warnings,
      };
    }

    return NextResponse.json(extracted);
  } catch (err) {
    return NextResponse.json(
      { error: err instanceof Error ? err.message : 'Unexpected extraction error.' },
      { status: 500 }
    );
  }
}
