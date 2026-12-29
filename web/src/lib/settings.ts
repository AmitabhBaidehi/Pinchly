import { getSupabaseClient } from './supabase';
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

/**
 * Fetches the authenticated user's settings from Supabase (`public.user_settings`)
 * and mirrors them into localStorage so Desktop, Laptop, and iPhone stay in sync.
 */
export async function syncSettingsFromCloud(): Promise<PinchlySettings> {
  const local = loadSettings();
  const client = getSupabaseClient();
  if (!client) return local;

  try {
    const { data: userData } = await client.auth.getUser();
    const userId = userData.user?.id;
    if (!userId) return local;

    const { data, error } = await client
      .from('user_settings')
      .select('settings')
      .eq('user_id', userId)
      .maybeSingle();

    if (error || !data?.settings) return local;
    const merged: PinchlySettings = {
      ...DEFAULT_SETTINGS,
      ...local,
      ...(data.settings as Partial<PinchlySettings>),
    };
    saveSettings(merged);
    return merged;
  } catch {
    return local;
  }
}

/**
 * Saves settings to localStorage immediately and upserts to Supabase (`public.user_settings`).
 * Returns whether cloud sync succeeded.
 */
export async function saveSettingsWithCloud(settings: PinchlySettings): Promise<{
  synced: boolean;
  error?: string;
}> {
  saveSettings(settings);
  const client = getSupabaseClient();
  if (!client) return { synced: false };

  try {
    const { data: userData } = await client.auth.getUser();
    const userId = userData.user?.id;
    if (!userId) return { synced: false };

    const { error } = await client
      .from('user_settings')
      .upsert(
        { user_id: userId, settings },
        { onConflict: 'user_id' }
      );

    if (error) return { synced: false, error: error.message };
    return { synced: true };
  } catch (err) {
    return {
      synced: false,
      error: err instanceof Error ? err.message : 'Cloud sync failed.',
    };
  }
}
