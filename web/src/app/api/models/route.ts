import { NextResponse } from 'next/server';
import { requireAuthenticatedUser } from '@/lib/auth-server';
import { discoverModels } from '@/lib/model-discovery';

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

    const result = await discoverModels(provider, apiKey);
    return NextResponse.json({
      ok: true,
      provider,
      ...result,
    });
  } catch (err) {
    return NextResponse.json(
      { error: err instanceof Error ? err.message : 'Connection test failed.' },
      { status: 500 }
    );
  }
}
