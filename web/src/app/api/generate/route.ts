import { NextResponse } from 'next/server';
import { z } from 'zod';
import { requireAuthenticatedUser } from '@/lib/auth-server';
import { discoverModels } from '@/lib/model-discovery';
import { isBlockedHost } from '@/lib/url-utils';
import {
  NOTE_CATEGORIES,
  SMART_AUTO_LENGTH_THRESHOLD,
  type AiProviderMode,
  type ExtractedContent,
  type NoteCategory,
  type NoteSchema,
} from '@/lib/types';

const NoteSchemaZod = z.object({
  title: z.string().min(1),
  category: z.enum(NOTE_CATEGORIES as [NoteCategory, ...NoteCategory[]]),
  summary: z.string(),
  keyTakeaways: z.array(z.string()).default([]),
  sections: z
    .array(
      z.object({
        heading: z.string(),
        items: z.array(z.string()),
      })
    )
    .default([]),
  prompts: z
    .array(
      z.object({
        title: z.string(),
        content: z.string(),
      })
    )
    .default([]),
  resources: z
    .array(
      z.object({
        name: z.string(),
        url: z.string().default(''),
        type: z.string().optional(),
        note: z.string().optional(),
      })
    )
    .default([]),
  tags: z.array(z.string()).default([]),
  actionableNextStep: z.string().optional(),
  actionableUrl: z.string().url().optional().or(z.literal('')).transform((v) => v || undefined),
});

function buildPrompt(content: ExtractedContent, categoryOverride?: string, userNotes?: string, language = 'English') {
  const linksBlock =
    content.links && content.links.length > 0
      ? `Links Found in Source:\n${content.links.map((l) => `- ${l.label}: ${l.url}`).join('\n')}`
      : '';

  const sourceBlob = [
    `Title: ${content.title}`,
    `Platform: ${content.platform}`,
    `URL: ${content.canonicalUrl}`,
    content.author ? `Author: ${content.author}` : '',
    content.description ? `Description:\n${content.description}` : '',
    content.transcriptText ? `Transcript:\n${content.transcriptText}` : '',
    content.bodyText ? `Body Text:\n${content.bodyText}` : '',
    linksBlock,
    userNotes ? `User Notes / Caption:\n${userNotes}` : '',
  ]
    .filter(Boolean)
    .join('\n\n')
    .slice(0, 32_000);

  return {
    system: `You are Pinchly, an expert knowledge structuring assistant. Convert raw web/video/social content into a rich, specific, concrete, strictly grounded JSON note in ${language}.

CRITICAL QUALITY RULES:
1. NO GENERIC FLUFF. Extract ALL concrete, relevant information present in the source — whether from the transcript, caption, OCR, or video text: exact tool/app names, API names, settings, numbers, steps, workflows, formulas, tips, warnings, exact phrases, and configurations. Do NOT drop relevant details just because they aren't a prompt.
2. VERBATIM PROMPTS, COMMANDS & ON-SCREEN TEXT: If the source includes ANY AI prompt, system prompt, instruction template, CLI command, script, formula, code snippet, or important text block shown in the video, copy it **word-for-word** into the "prompts" array (or keep exact wording inside the matching section). NEVER summarize or paraphrase exact text away.
3. ALL MENTIONED TOOLS, REPOS & LINKS: List every GitHub repo, app, tool, API, library, framework, or official website mentioned by name — EVEN IF no URL appears in the caption or video! Put the name in "resources" with "url": "" if unknown (or its official HTTPS URL if certain). Our server will automatically search GitHub and Google Search to find and live-verify every link.
4. Do NOT invent facts, features, or fake URLs. Do NOT include generic Facebook/Instagram share links inside "resources".

Return ONLY valid JSON matching this exact structure:
{
  "title": "concise clear title",
  "category": "one of: ${NOTE_CATEGORIES.join(' | ')}",
  "summary": "2-3 sentence specific summary",
  "keyTakeaways": ["specific takeaway 1", "specific takeaway 2"],
  "sections": [
    { "heading": "e.g. Ingredients / Workflow Steps / Key Concepts / Configuration", "items": ["concrete item 1", "concrete item 2"] }
  ],
  "prompts": [
    { "title": "short label e.g. YouTube Automation System Prompt", "content": "exact verbatim prompt, command, or code snippet from the source" }
  ],
  "resources": [
    { "name": "Tool / GitHub Repo / API name", "url": "exact URL from source, official HTTPS URL, or empty string", "type": "github | tool | api | docs | app | website", "note": "short 5-10 word reason it was mentioned" }
  ],
  "tags": ["short-tag-1", "short-tag-2"],
  "actionableNextStep": "one short practical next step",
  "actionableUrl": "best matching official/tool/repo URL (not the social media share link if a real tool/repo URL applies). Otherwise omit."
}
${categoryOverride ? `Use category "${categoryOverride}".` : 'Pick the best matching category.'}`,
    user: sourceBlob,
  };
}

function isSocialShareHost(urlStr: string): boolean {
  try {
    const host = new URL(urlStr).hostname.toLowerCase().replace(/^www\./, '');
    return (
      host === 'facebook.com' ||
      host === 'm.facebook.com' ||
      host === 'fb.watch' ||
      host === 'instagram.com' ||
      host === 'tiktok.com' ||
      host === 'x.com' ||
      host === 'twitter.com'
    );
  } catch {
    return false;
  }
}

/**
 * Live-verifies a single URL (SSRF-safe) and returns the final reachable URL or undefined.
 */
async function verifyUrl(
  candidate: string | undefined,
  knownUrls: Set<string>
): Promise<string | undefined> {
  if (!candidate) return undefined;
  let parsed: URL;
  try {
    parsed = new URL(candidate.trim());
  } catch {
    return undefined;
  }
  if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') return undefined;
  if (isBlockedHost(parsed.hostname)) return undefined;

  const normalized = parsed.toString();
  if (knownUrls.has(normalized) || knownUrls.has(candidate.trim())) {
    return normalized;
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 4000);
  try {
    let res = await fetch(normalized, {
      method: 'HEAD',
      redirect: 'follow',
      signal: controller.signal,
      headers: { 'User-Agent': 'PinchlyLinkCheck/1.0' },
    });
    if (res.status === 405 || res.status === 403 || res.status === 400) {
      res = await fetch(normalized, {
        method: 'GET',
        redirect: 'follow',
        signal: controller.signal,
        headers: { 'User-Agent': 'PinchlyLinkCheck/1.0' },
      });
    }
    if (!res.ok) return undefined;
    const finalParsed = new URL(res.url || normalized);
    if (isBlockedHost(finalParsed.hostname)) return undefined;
    return res.url || normalized;
  } catch {
    return undefined;
  } finally {
    clearTimeout(timer);
  }
}

/**
 * Searches the public GitHub Repositories API for a mentioned repo/project.
 */
async function searchGitHubRepo(query: string): Promise<string | undefined> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 4500);
  try {
    const res = await fetch(
      `https://api.github.com/search/repositories?q=${encodeURIComponent(query)}&per_page=1`,
      {
        signal: controller.signal,
        headers: {
          Accept: 'application/vnd.github+json',
          'User-Agent': 'PinchlyLinkFinder/1.0',
        },
      }
    );
    if (!res.ok) return undefined;
    const data = (await res.json()) as {
      items?: Array<{ html_url?: string }>;
    };
    return data.items?.[0]?.html_url;
  } catch {
    return undefined;
  } finally {
    clearTimeout(timer);
  }
}

/**
 * Uses Gemini Google Search grounding to find official URLs for tools/repos/APIs
 * that had no link in the original video/post.
 */
async function lookupUrlsWithGeminiSearch(
  names: Array<{ name: string; type?: string; note?: string }>,
  apiKey: string,
  model: string
): Promise<Record<string, string>> {
  if (!apiKey || names.length === 0) return {};

  const targetModel = model.trim() || (await discoverModels('gemini', apiKey)).recommended;
  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(
    targetModel
  )}:generateContent?key=${encodeURIComponent(apiKey)}`;

  const listText = names
    .slice(0, 8)
    .map((n, i) => `${i + 1}. ${n.name}${n.type ? ` (${n.type})` : ''}${n.note ? ` — ${n.note}` : ''}`)
    .join('\n');

  const prompt = `Search the web and find the official homepage, documentation, or GitHub repository URL for each item below.
Return ONLY a JSON object mapping the exact item name to its verified HTTPS URL (omit any item you cannot find).
Example: {"YouTube Data API": "https://developers.google.com/youtube/v3"}

Items:
${listText}`;

  const tryTool = async (toolPayload: Record<string, unknown>) => {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 9000);
    try {
      const res = await fetch(endpoint, {
        method: 'POST',
        signal: controller.signal,
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          contents: [{ role: 'user', parts: [{ text: prompt }] }],
          tools: [toolPayload],
          generationConfig: { temperature: 0.0 },
        }),
      });
      if (!res.ok) return null;
      const data = (await res.json()) as {
        candidates?: Array<{ content?: { parts?: Array<{ text?: string }> } }>;
      };
      const raw = data.candidates?.[0]?.content?.parts?.[0]?.text || '';
      const jsonMatch = raw.match(/\{[\s\S]*\}/);
      if (!jsonMatch) return null;
      return JSON.parse(jsonMatch[0]) as Record<string, string>;
    } catch {
      return null;
    } finally {
      clearTimeout(timer);
    }
  };

  return (
    (await tryTool({ google_search: {} })) ||
    (await tryTool({ googleSearch: {} })) ||
    {}
  );
}

/**
 * Enriches and live-verifies all mentioned resources + actionableUrl.
 * Uses source links first, then GitHub API search, then Gemini Google Search grounding.
 */
async function enrichAndVerifySchema(
  schema: NoteSchema,
  knownUrls: Set<string>,
  geminiApiKey?: string,
  geminiModelId?: string
): Promise<NoteSchema> {
  const resources = (schema.resources || [])
    .filter((r) => r.name?.trim())
    .slice(0, 12);

  // 1. Live-verify any URLs already provided by the AI or source
  const verifiedResources = await Promise.all(
    resources.map(async (r) => {
      if (r.url && !isSocialShareHost(r.url)) {
        const verified = await verifyUrl(r.url, knownUrls);
        if (verified) return { ...r, url: verified };
      }
      return { ...r, url: '' };
    })
  );

  // 2. For GitHub-type resources still missing a URL, search GitHub API directly
  const afterGithub = await Promise.all(
    verifiedResources.map(async (r) => {
      if (r.url) return r;
      const looksLikeRepo =
        r.type?.toLowerCase() === 'github' ||
        /github|repo|open[- ]?source/i.test(`${r.name} ${r.note || ''}`);
      if (looksLikeRepo) {
        const found = await searchGitHubRepo(r.name);
        if (found) return { ...r, url: found, type: r.type || 'github' };
      }
      return r;
    })
  );

  // 3. For anything still missing a URL, run Gemini Google Search grounding (if key exists)
  const missing = afterGithub.filter((r) => !r.url);
  let searchedMap: Record<string, string> = {};
  if (missing.length > 0 && geminiApiKey?.trim()) {
    try {
      searchedMap = await lookupUrlsWithGeminiSearch(
        missing,
        geminiApiKey.trim(),
        geminiModelId || ''
      );
    } catch {
      searchedMap = {};
    }
  }

  const finalResources = await Promise.all(
    afterGithub.map(async (r) => {
      if (r.url) return r;
      const matchKey = Object.keys(searchedMap).find(
        (k) => k.toLowerCase().trim() === r.name.toLowerCase().trim()
      );
      const candidate = matchKey ? searchedMap[matchKey] : undefined;
      if (candidate && !isSocialShareHost(candidate)) {
        const verified = await verifyUrl(candidate, knownUrls);
        if (verified) return { ...r, url: verified };
      }
      return r;
    })
  );

  // Deduplicate by URL (keeping resources without URL only if name is useful)
  const seenUrls = new Set<string>();
  const dedupedResources = finalResources.filter((r) => {
    if (!r.url) return true;
    const key = r.url.toLowerCase().replace(/\/+$/, '');
    if (seenUrls.has(key)) return false;
    seenUrls.add(key);
    return true;
  });

  // 4. Verify actionableUrl; prefer a verified resource URL over a bare social link
  let actionableUrl = await verifyUrl(schema.actionableUrl, knownUrls);
  if ((!actionableUrl || isSocialShareHost(actionableUrl)) && dedupedResources.length > 0) {
    const firstVerified = dedupedResources.find((r) => r.url && !isSocialShareHost(r.url));
    if (firstVerified) actionableUrl = firstVerified.url;
  }

  return {
    ...schema,
    resources: dedupedResources,
    prompts: (schema.prompts || []).filter((p) => p.content?.trim()),
    actionableUrl,
  };
}

function parseJsonObject(raw: string): NoteSchema {
  const cleaned = raw
    .trim()
    .replace(/^```json\s*/i, '')
    .replace(/^```\s*/i, '')
    .replace(/\s*```$/, '')
    .trim();
  const parsed = JSON.parse(cleaned);
  return NoteSchemaZod.parse(parsed);
}

async function callGroq(
  apiKey: string,
  model: string,
  prompt: { system: string; user: string }
): Promise<{ schema: NoteSchema; modelUsed: string }> {
  const attempt = async (m: string) => {
    const res = await fetch('https://api.groq.com/openai/v1/chat/completions', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${apiKey}`,
      },
      body: JSON.stringify({
        model: m,
        temperature: 0.2,
        response_format: { type: 'json_object' },
        messages: [
          { role: 'system', content: prompt.system },
          { role: 'user', content: prompt.user },
        ],
      }),
    });
    if (!res.ok) {
      const errText = await res.text();
      const err = new Error(`Groq error (${res.status}): ${errText.slice(0, 180)}`) as Error & { status?: number };
      err.status = res.status;
      throw err;
    }
    const data = (await res.json()) as {
      choices?: Array<{ message?: { content?: string } }>;
    };
    const content = data.choices?.[0]?.message?.content;
    if (!content) throw new Error('Empty response from Groq.');
    return parseJsonObject(content);
  };

  let target = model.trim();
  if (!target) {
    target = (await discoverModels('groq', apiKey)).recommended;
  }

  try {
    return { schema: await attempt(target), modelUsed: target };
  } catch (err) {
    const status = (err as { status?: number }).status;
    if (status === 404 || status === 400) {
      const discovered = (await discoverModels('groq', apiKey)).recommended;
      if (discovered && discovered !== target) {
        return { schema: await attempt(discovered), modelUsed: discovered };
      }
    }
    throw err;
  }
}

async function callGemini(
  apiKey: string,
  model: string,
  prompt: { system: string; user: string }
): Promise<{ schema: NoteSchema; modelUsed: string }> {
  const attempt = async (m: string) => {
    const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(
      m
    )}:generateContent?key=${encodeURIComponent(apiKey)}`;

    const res = await fetch(endpoint, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: prompt.system }] },
        contents: [{ role: 'user', parts: [{ text: prompt.user }] }],
        generationConfig: {
          temperature: 0.2,
          responseMimeType: 'application/json',
        },
      }),
    });
    if (!res.ok) {
      const errText = await res.text();
      const err = new Error(`Gemini error (${res.status}): ${errText.slice(0, 180)}`) as Error & { status?: number };
      err.status = res.status;
      throw err;
    }
    const data = (await res.json()) as {
      candidates?: Array<{ content?: { parts?: Array<{ text?: string }> } }>;
    };
    const text = data.candidates?.[0]?.content?.parts?.[0]?.text;
    if (!text) throw new Error('Empty response from Gemini.');
    return parseJsonObject(text);
  };

  let target = model.trim();
  if (!target) {
    target = (await discoverModels('gemini', apiKey)).recommended;
  }

  try {
    return { schema: await attempt(target), modelUsed: target };
  } catch (err) {
    const status = (err as { status?: number }).status;
    if (status === 404 || status === 400) {
      const discovered = (await discoverModels('gemini', apiKey)).recommended;
      if (discovered && discovered !== target) {
        return { schema: await attempt(discovered), modelUsed: discovered };
      }
    }
    throw err;
  }
}

function buildOfflineSchema(content: ExtractedContent, categoryOverride?: string, userNotes?: string): NoteSchema {
  const rawText = [content.description, content.bodyText, content.transcriptText, userNotes]
    .filter(Boolean)
    .join('\n');
  const sentences = rawText
    .split(/(?<=[.!?])\s+|\n+/)
    .map((s) => s.trim())
    .filter((s) => s.length > 25)
    .slice(0, 5);

  const validCategory = NOTE_CATEGORIES.includes(categoryOverride as NoteCategory)
    ? (categoryOverride as NoteCategory)
    : 'General';

  return {
    title: content.title || 'Saved Link',
    category: validCategory,
    summary: sentences[0] || content.description || `Saved from ${content.platform}.`,
    keyTakeaways: sentences.slice(1, 4),
    sections: userNotes
      ? [{ heading: 'Saved Notes', items: [userNotes] }]
      : [],
    tags: [content.platform.toLowerCase()],
  };
}

export async function POST(req: Request) {
  const auth = await requireAuthenticatedUser(req);
  if ('errorResponse' in auth) return auth.errorResponse;

  try {
    const body = (await req.json()) as {
      content: ExtractedContent;
      aiMode?: AiProviderMode;
      geminiApiKey?: string;
      geminiModelId?: string;
      groqApiKey?: string;
      groqModelId?: string;
      categoryOverride?: string;
      userNotes?: string;
      language?: string;
    };

    const { content, categoryOverride, userNotes, language = 'English' } = body;
    const mode: AiProviderMode = body.aiMode || 'smartAuto';
    const hasGemini = Boolean(body.geminiApiKey?.trim());
    const hasGroq = Boolean(body.groqApiKey?.trim());

    if (mode === 'offline' || (!hasGemini && !hasGroq)) {
      return NextResponse.json({
        schema: buildOfflineSchema(content, categoryOverride, userNotes),
        usedProvider: 'offline',
        isFallback: mode !== 'offline',
        fallbackReason:
          mode === 'offline'
            ? undefined
            : 'No AI API key configured. Saved using offline extractor.',
      });
    }

    const totalLen =
      (content.title?.length || 0) +
      (content.description?.length || 0) +
      (content.transcriptText?.length || content.bodyText?.length || 0) +
      (userNotes?.length || 0);

    let primary: 'groq' | 'gemini' =
      mode === 'groq'
        ? 'groq'
        : mode === 'gemini'
        ? 'gemini'
        : totalLen <= SMART_AUTO_LENGTH_THRESHOLD
        ? 'groq'
        : 'gemini';

    if (mode === 'smartAuto') {
      if (primary === 'groq' && !hasGroq && hasGemini) primary = 'gemini';
      if (primary === 'gemini' && !hasGemini && hasGroq) primary = 'groq';
    }

    const prompt = buildPrompt(content, categoryOverride, userNotes, language);

    const runProvider = (p: 'groq' | 'gemini') =>
      p === 'groq'
        ? callGroq(body.groqApiKey!.trim(), body.groqModelId || '', prompt)
        : callGemini(body.geminiApiKey!.trim(), body.geminiModelId || '', prompt);

    const knownUrls = new Set<string>([
      content.sourceUrl,
      content.canonicalUrl,
      ...(content.links || []).map((l) => l.url),
    ]);

    try {
      const { schema, modelUsed } = await runProvider(primary);
      const enriched = await enrichAndVerifySchema(
        schema,
        knownUrls,
        body.geminiApiKey,
        body.geminiModelId
      );
      return NextResponse.json({
        schema: enriched,
        usedProvider: primary,
        resolvedModel: modelUsed,
        isFallback: false,
      });
    } catch (primaryErr) {
      const secondary: 'groq' | 'gemini' = primary === 'groq' ? 'gemini' : 'groq';
      const canFallback =
        (secondary === 'groq' && hasGroq) || (secondary === 'gemini' && hasGemini);

      if (canFallback) {
        try {
          const { schema, modelUsed } = await runProvider(secondary);
          const enriched = await enrichAndVerifySchema(
            schema,
            knownUrls,
            body.geminiApiKey,
            body.geminiModelId
          );
          return NextResponse.json({
            schema: enriched,
            usedProvider: secondary,
            resolvedModel: modelUsed,
            isFallback: true,
            fallbackReason:
              primaryErr instanceof Error ? primaryErr.message : `${primary} failed; used ${secondary}.`,
          });
        } catch (secondaryErr) {
          return NextResponse.json(
            {
              error:
                secondaryErr instanceof Error ? secondaryErr.message : 'Both AI providers failed.',
            },
            { status: 502 }
          );
        }
      }

      return NextResponse.json(
        { error: primaryErr instanceof Error ? primaryErr.message : 'AI generation failed.' },
        { status: 502 }
      );
    }
  } catch (err) {
    return NextResponse.json(
      { error: err instanceof Error ? err.message : 'Invalid generation request.' },
      { status: 400 }
    );
  }
}
