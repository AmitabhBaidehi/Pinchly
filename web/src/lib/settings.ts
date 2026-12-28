import {
  DEFAULT_GEMINI_MODEL,
  DEFAULT_GROQ_MODEL,
  type PinchlySettings,
} from './types';

const SETTINGS_KEY = 'pinchly_settings_v1';

export const DEFAULT_SETTINGS: PinchlySettings = {
  aiMode: 'smartAuto',
  geminiApiKey: '',
  geminiModelId: DEFAULT_GEMINI_MODEL,
  groqApiKey: '',
  groqModelId: DEFAULT_GROQ_MODEL,
  notionToken: '',
  notionDatabaseId: '',
  metaAccessToken: '',
  language: 'English',
};

export function loadSettings(): PinchlySettings {
  if (typeof window === 'undefined') return DEFAULT_SETTINGS;
  try {
    const raw = window.localStorage.getItem(SETTINGS_KEY);
    if (!raw) return DEFAULT_SETTINGS;
    return { ...DEFAULT_SETTINGS, ...(JSON.parse(raw) as Partial<PinchlySettings>) };
  } catch {
    return DEFAULT_SETTINGS;
  }
}

export function saveSettings(settings: PinchlySettings): void {
  if (typeof window === 'undefined') return;
  window.localStorage.setItem(SETTINGS_KEY, JSON.stringify(settings));
}
