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
    system: `You are Pinchly, an expert knowledge structuring assistant. Convert raw web/video/social content into a crisp, accurate, strictly grounded JSON note in ${language}. Do not invent facts not present in the source.
Return ONLY valid JSON matching this exact structure:
{
  "title": "concise clear title",
  "category": "one of: ${NOTE_CATEGORIES.join(' | ')}",
  "summary": "2-3 sentence summary",
  "keyTakeaways": ["bullet 1", "bullet 2"],
  "sections": [
    { "heading": "e.g. Ingredients / Steps / Places / Tools / Concepts", "items": ["item 1", "item 2"] }
  ],
  "tags": ["short-tag-1", "short-tag-2"],
  "actionableNextStep": "one short practical next step",
  "actionableUrl": "exact URL from 'Links Found in Source' matching the next step. If no source link exists but the content names a specific well-known tool, repo, or official site, provide its official HTTPS URL (our server will live-verify it before showing it). Otherwise omit."
}
${categoryOverride ? `Use category "${categoryOverride}".` : 'Pick the best matching category.'}`,
    user: sourceBlob,
  };
}

/**
 * Live-verifies an AI-suggested URL before returning it to the client.
 * Blocks private/loopback hosts (SSRF protection) and drops 404/unreachable URLs.
 */
async function verifyActionableUrl(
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
  // Source-extracted links are already grounded; no extra probe needed
  if (knownUrls.has(normalized) || knownUrls.has(candidate.trim())) {
    return normalized;
  }

  // AI-suggested URL (not in source links): live-verify with a fast timeout
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 4000);
  try {
    let res = await fetch(normalized, {
      method: 'HEAD',
      redirect: 'follow',
      signal: controller.signal,
      headers: { 'User-Agent': 'PinchlyLinkCheck/1.0' },
    });
    if (res.status === 405 || res.status === 403) {
      res = await fetch(normalized, {
        method: 'GET',
        redirect: 'follow',
        signal: controller.signal,
        headers: { 'User-Agent': 'PinchlyLinkCheck/1.0' },
      });
    }
    return res.ok ? res.url || normalized : undefined;
  } catch {
    return undefined;
  } finally {
    clearTimeout(timer);
  }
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
      schema.actionableUrl = await verifyActionableUrl(schema.actionableUrl, knownUrls);
      return NextResponse.json({
        schema,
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
          schema.actionableUrl = await verifyActionableUrl(schema.actionableUrl, knownUrls);
          return NextResponse.json({
            schema,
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
