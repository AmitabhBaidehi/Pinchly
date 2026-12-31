'use client';

import { useEffect, useState } from 'react';
import { usePathname, useRouter } from 'next/navigation';
import type { Session } from '@supabase/supabase-js';
import { ShieldCheck } from 'lucide-react';
import { getSupabaseClient, isGoogleOAuthSession, isSupabaseConfigured } from '@/lib/supabase';
import { TabBar } from './TabBar';
import { TopBar } from './TopBar';

type GateStatus = 'checking' | 'signed-out' | 'needs-mfa' | 'ready';

export function AuthGate({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  const router = useRouter();
  const isLoginRoute = pathname === '/login';
  const isPublicRoute = isLoginRoute || pathname === '/privacy';

  const [status, setStatus] = useState<GateStatus>(() =>
    isSupabaseConfigured() ? 'checking' : 'ready'
  );

  // 1. Subscribe to Supabase Auth ONCE (never re-subscribe on route changes)
  useEffect(() => {
    if (!isSupabaseConfigured()) {
      setStatus('ready');
      return;
    }

    const client = getSupabaseClient();
    if (!client) {
      setStatus('ready');
      return;
    }

    let active = true;

    async function evaluateSession(session: Session | null) {
      if (!active) return;
      if (!session) {
        setStatus('signed-out');
        return;
      }

      // Skip app-level authenticator 2FA when the current session signed in via Google OAuth
      if (isGoogleOAuthSession(session)) {
        if (active) setStatus('ready');
        return;
      }

      // Check MFA assurance level safely for email/password sessions
      try {
        const { data: aal } = await client!.auth.mfa.getAuthenticatorAssuranceLevel();
        if (!active) return;
        if (aal?.nextLevel === 'aal2' && aal?.currentLevel !== 'aal2') {
          setStatus('needs-mfa');
          return;
        }
      } catch {
        // if MFA check fails transiently, don't trap the user on a spinner
      }

      if (active) setStatus('ready');
    }

    const safety = setTimeout(() => {
      if (active) {
        setStatus((prev) => (prev === 'checking' ? 'signed-out' : prev));
      }
    }, 3500);

    client.auth
      .getSession()
      .then(({ data }) => evaluateSession(data.session))
      .catch(() => {
        if (active) setStatus('signed-out');
      });

    const { data: sub } = client.auth.onAuthStateChange((_event, session) => {
      // Defer out of GoTrue's internal lock callback
      setTimeout(() => evaluateSession(session), 0);
    });

    return () => {
      active = false;
      clearTimeout(safety);
      sub.subscription.unsubscribe();
    };
  }, []);

  // 2. Pure route guard — instant transitions once signed in!
  useEffect(() => {
    if (status === 'checking' || pathname === '/privacy') return;

    if (status === 'signed-out' && !isLoginRoute) {
      router.replace('/login');
    } else if (status === 'needs-mfa' && !isLoginRoute) {
      router.replace('/login?mfa=1');
    } else if (status === 'ready' && isLoginRoute) {
      router.replace('/');
    }
  }, [status, pathname, isLoginRoute, router]);

  if (pathname === '/privacy') {
    return (
      <div className="appShell">
        <main className="appMain">{children}</main>
      </div>
    );
  }

  if (status === 'checking' && !isPublicRoute) {
    return (
      <div
        style={{
          minHeight: '100dvh',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          justifyContent: 'center',
          gap: 10,
          color: 'var(--text-secondary)',
          fontSize: '0.9rem',
        }}
      >
        <ShieldCheck size={28} color="var(--primary)" />
        <span>Checking secure session…</span>
      </div>
    );
  }

  const showApp = status === 'ready' && !isLoginRoute;
  const showLogin = isLoginRoute;

  return (
    <>
      <div className="appShell">
        {showApp && <TopBar />}
        <main className="appMain">{showApp || showLogin ? children : null}</main>
      </div>
      {showApp && <TabBar />}
    </>
  );
}
