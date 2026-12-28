import { createClient } from '@supabase/supabase-js';
import { NextResponse } from 'next/server';

export interface VerifiedUser {
  id: string;
  email?: string;
}

/**
 * Verifies the caller's Supabase JWT on protected API routes.
 * Prevents unauthenticated abuse / open proxy attacks once deployed online.
 */
export async function requireAuthenticatedUser(
  req: Request
): Promise<{ user: VerifiedUser } | { errorResponse: NextResponse }> {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const anonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;

  if (!url || !anonKey) {
    return {
      errorResponse: NextResponse.json(
        { error: 'Authentication is not configured on the server.' },
        { status: 503 }
      ),
    };
  }

  const authHeader = req.headers.get('authorization') || '';
  const match = authHeader.match(/^Bearer\s+(.+)$/i);
  const token = match?.[1]?.trim();

  if (!token) {
    return {
      errorResponse: NextResponse.json(
        { error: 'Unauthorized. Please sign in first.' },
        { status: 401 }
      ),
    };
  }

  const supabase = createClient(url, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data, error } = await supabase.auth.getUser(token);
  if (error || !data.user) {
    return {
      errorResponse: NextResponse.json(
        { error: 'Invalid or expired session. Please sign in again.' },
        { status: 401 }
      ),
    };
  }

  return {
    user: {
      id: data.user.id,
      email: data.user.email,
    },
  };
}
