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
  if (
    lower.includes('flash') &&
    !lower.includes('lite') &&
    !lower.includes('thinking') &&
    !lower.includes('tts') &&
    !lower.includes('image')
  ) {
    return 100;
  }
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

export async function discoverModels(
  provider: 'gemini' | 'groq',
  apiKey: string
): Promise<{ models: string[]; recommended: string }> {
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
      throw new Error(data.error?.message || `Gemini rejected the key (${res.status}).`);
    }

    const models = (data.models || [])
      .filter((m) => (m.supportedGenerationMethods || []).includes('generateContent'))
      .map((m) => (m.name || '').replace(/^models\//, ''))
      .filter(
        (id) =>
          id &&
          id.startsWith('gemini-') &&
          !id.includes('embedding') &&
          !id.includes('imagen') &&
          !id.includes('veo') &&
          !id.includes('aqa')
      )
      .sort((a, b) => scoreGeminiModel(b) - scoreGeminiModel(a) || b.localeCompare(a));

    if (models.length === 0) {
      throw new Error('API key valid, but no generateContent Gemini models were returned.');
    }
    return { models, recommended: models[0] };
  }

  const res = await fetch('https://api.groq.com/openai/v1/models', {
    headers: { Authorization: `Bearer ${apiKey}` },
    cache: 'no-store',
  });
  const data = (await res.json()) as {
    data?: GroqModelItem[];
    error?: { message?: string };
  };
  if (!res.ok) {
    throw new Error(data.error?.message || `Groq rejected the key (${res.status}).`);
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
    throw new Error('API key valid, but no chat models were returned.');
  }
  return { models, recommended: models[0] };
}
