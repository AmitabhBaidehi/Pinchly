import { createClient, type Session, type SupabaseClient } from '@supabase/supabase-js';

let cachedClient: SupabaseClient | null = null;

export function isSupabaseConfigured(): boolean {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  return Boolean(url && key && !key.includes('your_anon_or_publishable_key_here'));
}

export function getSupabaseClient(): SupabaseClient | null {
  if (!isSupabaseConfigured()) return null;
  if (cachedClient) return cachedClient;
  cachedClient = createClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!
  );
  return cachedClient;
}

/**
 * Returns true when the *current* session authenticated via Google OAuth
 * (checking the JWT `amr` claim first, with `app_metadata.provider` fallback).
 * Used to skip app-level TOTP authenticator prompts after Google Sign-In
 * while still requiring TOTP for email/password logins.
 */
export function isGoogleOAuthSession(session: Session | null): boolean {
  if (!session) return false;
  try {
    const parts = session.access_token?.split('.');
    if (parts && parts.length >= 2) {
      const base64 = parts[1].replace(/-/g, '+').replace(/_/g, '/');
      const padded = base64 + '='.repeat((4 - (base64.length % 4)) % 4);
      const payload = JSON.parse(atob(padded)) as {
        amr?: Array<{ method?: string; provider?: string }>;
      };
      if (Array.isArray(payload.amr) && payload.amr.length > 0) {
        const usedPassword = payload.amr.some((a) => a.method === 'password');
        const usedOAuth = payload.amr.some((a) => a.method === 'oauth');
        if (usedOAuth && !usedPassword) return true;
        if (usedPassword) return false;
      }
    }
  } catch {
    // Fall back to app_metadata below
  }
  return session.user?.app_metadata?.provider === 'google';
}
