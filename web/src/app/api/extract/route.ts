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
import type { ExtractedContent, ExtractedLink } from '@/lib/types';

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

function extractUrlsFromText(text: string): ExtractedLink[] {
  const matches = text.match(/https?:\/\/[^\s<>"{}|\\^`[\])]+/gi) || [];
  const seen = new Set<string>();
  const links: ExtractedLink[] = [];
  for (const raw of matches) {
    const clean = raw.replace(/[.,;:!?]+$/, '');
    if (seen.has(clean)) continue;
    if (/youtube\.com\/(channel|c|user)|youtu\.be|t\.co|bit\.ly\/.*sub/i.test(clean)) continue;
    seen.add(clean);
    let label = clean;
    try {
      const u = new URL(clean);
      label = `${u.hostname.replace(/^www\./, '')}${u.pathname === '/' ? '' : u.pathname}`.slice(0, 48);
    } catch {
      // keep raw
    }
    links.push({ label, url: clean });
    if (links.length >= 25) break;
  }
  return links;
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

  const links = description ? extractUrlsFromText(description) : [];

  return {
    sourceUrl: url,
    canonicalUrl: normalizeUrl(url),
    platform: 'YouTube',
    title,
    author,
    description,
    transcriptText,
    thumbnailUrl,
    links,
    status: transcriptText ? 'full' : description ? 'partial' : 'metadataOnly',
    warnings,
  };
}

async function fetchMetaOembed(
  platform: 'Instagram' | 'Facebook',
  url: string,
  accessToken: string
): Promise<{
  title?: string;
  author?: string;
  description?: string;
  thumbnailUrl?: string;
} | null> {
  const endpoint =
    platform === 'Instagram'
      ? 'https://graph.facebook.com/v21.0/instagram_oembed'
      : url.includes('/video') || url.includes('fb.watch') || url.includes('/reel')
      ? 'https://graph.facebook.com/v21.0/oembed_video'
      : 'https://graph.facebook.com/v21.0/oembed_post';

  const res = await fetch(
    `${endpoint}?url=${encodeURIComponent(url)}&access_token=${encodeURIComponent(accessToken)}`,
    { cache: 'no-store' }
  );
  if (!res.ok) return null;

  const data = (await res.json()) as {
    title?: string;
    author_name?: string;
    thumbnail_url?: string;
    html?: string;
  };

  let description: string | undefined;
  if (data.html) {
    const $h = cheerio.load(data.html);
    const text = $h.text().replace(/\s+/g, ' ').trim();
    if (text.length > 10) description = text;
  }

  return {
    title: data.title || (data.author_name ? `${platform} by @${data.author_name}` : undefined),
    author: data.author_name,
    description,
    thumbnailUrl: data.thumbnail_url,
  };
}

async function extractInstagram(
  url: string,
  canonicalUrl: string,
  sharedDescription?: string,
  metaAccessToken?: string
): Promise<ExtractedContent> {
  const warnings: string[] = [];
  let title = 'Instagram Post';
  let author: string | undefined;
  let description = sharedDescription?.trim() || undefined;
  let thumbnailUrl: string | undefined;
  let bodyText: string | undefined;

  // 0. Official Meta oEmbed API (if BYOK token or server env is configured)
  const token = metaAccessToken?.trim() || process.env.META_OEMBED_ACCESS_TOKEN?.trim() || '';
  if (token) {
    try {
      const oembed = await fetchMetaOembed('Instagram', canonicalUrl, token);
      if (oembed) {
        if (oembed.title) title = oembed.title;
        if (oembed.author) author = oembed.author;
        if (oembed.thumbnailUrl) thumbnailUrl = oembed.thumbnailUrl;
        if (oembed.description) {
          bodyText = oembed.description;
          if (!description) description = oembed.description.slice(0, 320);
        }
      } else {
        warnings.push('Meta oEmbed token could not fetch this post (private or invalid token/permission).');
      }
    } catch {
      warnings.push('Meta oEmbed API request failed; falling back.');
    }
  }

  // 1. Try public embed/captioned HTML (works for many public Reels & posts without login)
  const shortcodeMatch = canonicalUrl.match(/instagram\.com\/(?:p|reel|reels|tv)\/([A-Za-z0-9_-]+)/i);
  if (!bodyText && shortcodeMatch?.[1]) {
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

  const combinedText = [bodyText, description].filter(Boolean).join('\n');
  const links = combinedText ? extractUrlsFromText(combinedText) : [];

  return {
    sourceUrl: url,
    canonicalUrl,
    platform: 'Instagram',
    title,
    author,
    description,
    bodyText,
    thumbnailUrl,
    links,
    status: hasContent ? 'partial' : 'loginRequired',
    warnings,
  };
}

export async function POST(req: Request) {
  const auth = await requireAuthenticatedUser(req);
  if ('errorResponse' in auth) return auth.errorResponse;

  try {
    const body = (await req.json()) as {
      url?: string;
      sharedDescription?: string;
      metaAccessToken?: string;
    };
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
      const ig = await extractInstagram(
        rawUrl,
        canonicalUrl,
        body.sharedDescription,
        body.metaAccessToken
      );
      return NextResponse.json(ig);
    }

    if (platform === 'Facebook') {
      const token =
        body.metaAccessToken?.trim() || process.env.META_OEMBED_ACCESS_TOKEN?.trim() || '';
      if (token) {
        try {
          const oembed = await fetchMetaOembed('Facebook', canonicalUrl, token);
          if (oembed) {
            const fbDesc = oembed.description || body.sharedDescription?.trim();
            return NextResponse.json({
              sourceUrl: rawUrl,
              canonicalUrl,
              platform: 'Facebook',
              title: oembed.title || 'Facebook Post',
              author: oembed.author,
              description: oembed.description?.slice(0, 320) || body.sharedDescription?.trim(),
              bodyText: oembed.description,
              thumbnailUrl: oembed.thumbnailUrl,
              links: fbDesc ? extractUrlsFromText(fbDesc) : [],
              status: oembed.description ? 'partial' : 'metadataOnly',
              warnings: [],
            } satisfies ExtractedContent);
          }
        } catch {
          // fall through to standard HTML fetch
        }
      }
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

      // Extract real hyperlinks from main content BEFORE stripping boilerplate
      const container = $('article').first().length ? $('article').first() : $('main').first().length ? $('main').first() : $('body');
      const seenLinks = new Set<string>();
      const pageLinks: ExtractedLink[] = [];
      container.find('a[href]').each((_, el) => {
        if (pageLinks.length >= 25) return;
        const href = $(el).attr('href')?.trim() || '';
        if (!href || href.startsWith('#') || href.startsWith('mailto:') || href.startsWith('javascript:')) return;
        try {
          const abs = new URL(href, finalUrl).toString();
          if (!/^https?:\/\//i.test(abs) || seenLinks.has(abs)) return;
          if (/\/(login|signin|signup|privacy|terms|share|intent\/tweet)/i.test(abs)) return;
          seenLinks.add(abs);
          const label = $(el).text().replace(/\s+/g, ' ').trim().slice(0, 60) || abs;
          pageLinks.push({ label, url: abs });
        } catch {
          // ignore malformed href
        }
      });

      // Strip boilerplate elements for clean article text
      $('script, style, nav, footer, header, aside, noscript, svg, iframe').remove();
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
        links: pageLinks,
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
