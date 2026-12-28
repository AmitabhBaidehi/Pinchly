import { getSupabaseClient } from './supabase';

/**
 * Calls a protected Pinchly API route with the current Supabase JWT attached.
 */
export async function authedFetch(input: RequestInfo | URL, init: RequestInit = {}): Promise<Response> {
  const client = getSupabaseClient();
  const headers = new Headers(init.headers || {});

  if (client) {
    const { data } = await client.auth.getSession();
    const token = data.session?.access_token;
    if (token) {
      headers.set('Authorization', `Bearer ${token}`);
    }
  }

  return fetch(input, { ...init, headers });
}
