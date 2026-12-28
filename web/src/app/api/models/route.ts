import { NextResponse } from 'next/server';
import { requireAuthenticatedUser } from '@/lib/auth-server';

interface GeminiModelItem {
  name?: string;
  supportedGenerationMethods?: string[];
}

interface GroqModelItem {
  id?: string;
  active?: boolean;
}

function scoreGeminiModel(id: string): number {
  const lower = id.toLowerCase();
  if (lower.includes('flash') && !lower.includes('lite') && !lower.includes('thinking') && !lower.includes('tts') && !lower.includes('image')) return 100;
  if (lower.includes('flash')) return 80;
  if (lower.includes('pro')) return 60;
  return 10;
}

function scoreGroqModel(id: string): number {
  const lower = id.toLowerCase();
  if (lower.includes('llama-3.3-70b')) return 100;
  if (lower.includes('llama-3') && lower.includes('70b')) return 90;
  if (lower.includes('llama-3') && lower.includes('8b')) return 80;
  if (lower.includes('qwen') || lower.includes('mixtral') || lower.includes('gemma')) return 60;
  return 20;
}

export async function POST(req: Request) {
  const auth = await requireAuthenticatedUser(req);
  if ('errorResponse' in auth) return auth.errorResponse;

  try {
    const body = (await req.json()) as {
      provider?: 'gemini' | 'groq';
      apiKey?: string;
    };

    const provider = body.provider;
    const apiKey = body.apiKey?.trim();

    if (!provider || !apiKey) {
      return NextResponse.json(
        { error: 'Provider and API key are required.' },
        { status: 400 }
      );
    }

    if (provider === 'gemini') {
      const res = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models?key=${encodeURIComponent(apiKey)}`,
        { cache: 'no-store' }
      );
      const data = (await res.json()) as {
        models?: GeminiModelItem[];
        error?: { message?: string };
      };
      if (!res.ok) {
        return NextResponse.json(
          { error: data.error?.message || `Gemini rejected the key (${res.status}).` },
          { status: res.status }
        );
      }

      const models = (data.models || [])
        .filter((m) =>
          (m.supportedGenerationMethods || []).includes('generateContent')
        )
        .map((m) => (m.name || '').replace(/^models\//, ''))
        .filter((id) => id && id.startsWith('gemini-') && !id.includes('embedding') && !id.includes('imagen') && !id.includes('veo') && !id.includes('aqa'))
        .sort((a, b) => scoreGeminiModel(b) - scoreGeminiModel(a) || b.localeCompare(a));

      if (models.length === 0) {
        return NextResponse.json(
          { error: 'API key valid, but no generateContent Gemini models were returned.' },
          { status: 404 }
        );
      }

      return NextResponse.json({
        ok: true,
        provider: 'gemini',
        models,
        recommended: models[0],
      });
    }

    if (provider === 'groq') {
      const res = await fetch('https://api.groq.com/openai/v1/models', {
        headers: { Authorization: `Bearer ${apiKey}` },
        cache: 'no-store',
      });
      const data = (await res.json()) as {
        data?: GroqModelItem[];
        error?: { message?: string };
      };
      if (!res.ok) {
        return NextResponse.json(
          { error: data.error?.message || `Groq rejected the key (${res.status}).` },
          { status: res.status }
        );
      }

      const models = (data.data || [])
        .filter((m) => m.id && m.active !== false)
        .map((m) => m.id!)
        .filter(
          (id) =>
            !id.toLowerCase().includes('whisper') &&
            !id.toLowerCase().includes('tts') &&
            !id.toLowerCase().includes('guard')
        )
        .sort((a, b) => scoreGroqModel(b) - scoreGroqModel(a) || b.localeCompare(a));

      if (models.length === 0) {
        return NextResponse.json(
          { error: 'API key valid, but no chat models were returned.' },
          { status: 404 }
        );
      }

      return NextResponse.json({
        ok: true,
        provider: 'groq',
        models,
        recommended: models[0],
      });
    }

    return NextResponse.json({ error: 'Unsupported provider.' }, { status: 400 });
  } catch (err) {
    return NextResponse.json(
      { error: err instanceof Error ? err.message : 'Connection test failed.' },
      { status: 500 }
    );
  }
}
