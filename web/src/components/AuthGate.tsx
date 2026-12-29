'use client';

import { useEffect, useState } from 'react';
import { usePathname, useRouter } from 'next/navigation';
import type { Session } from '@supabase/supabase-js';
import { ShieldCheck } from 'lucide-react';
import { getSupabaseClient, isSupabaseConfigured } from '@/lib/supabase';
import { TabBar } from './TabBar';
import { TopBar } from './TopBar';

export function AuthGate({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  const router = useRouter();
  const isLoginRoute = pathname === '/login';
  const isPublicRoute = isLoginRoute || pathname === '/privacy';

  const [checking, setChecking] = useState(true);
  const [allowed, setAllowed] = useState(false);

  useEffect(() => {
    let active = true;

    if (!isSupabaseConfigured() || pathname === '/privacy') {
      setAllowed(true);
      setChecking(false);
      return;
    }

    const client = getSupabaseClient();
    if (!client) {
      setAllowed(true);
      setChecking(false);
      return;
    }

    async function applySession(session: Session | null) {
      if (!active) return;

      if (!session) {
        if (isLoginRoute) {
          setAllowed(true);
        } else {
          setAllowed(false);
          router.replace('/login');
        }
        setChecking(false);
        return;
      }

      // Check MFA assurance level safely (never deadlock onAuthStateChange)
      let needsMfa = false;
      try {
        const { data: aalData } = await client!.auth.mfa.getAuthenticatorAssuranceLevel();
        needsMfa = aalData?.nextLevel === 'aal2' && aalData?.currentLevel !== 'aal2';
      } catch {
        needsMfa = false;
      }

      if (!active) return;

      if (needsMfa && !isLoginRoute) {
        setAllowed(false);
        router.replace('/login?mfa=1');
        setChecking(false);
        return;
      }

      if (isLoginRoute && !needsMfa) {
        setAllowed(false);
        router.replace('/');
      } else {
        setAllowed(true);
      }
      setChecking(false);
    }

    // Safety fallback so UI can never spin forever after an OAuth callback
    const safetyTimer = setTimeout(() => {
      if (active) {
        setChecking(false);
      }
    }, 4500);

    client.auth
      .getSession()
      .then(({ data }) => applySession(data.session))
      .catch(() => {
        if (active) {
          if (!isLoginRoute) router.replace('/login');
          setChecking(false);
        }
      });

    // Defer async work out of onAuthStateChange to avoid Supabase GoTrue lock deadlock
    const { data: sub } = client.auth.onAuthStateChange((_event, session) => {
      setTimeout(() => {
        applySession(session);
      }, 0);
    });

    return () => {
      active = false;
      clearTimeout(safetyTimer);
      sub.subscription.unsubscribe();
    };
  }, [pathname, isLoginRoute, router]);

  if (checking && !isPublicRoute) {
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

  return (
    <div className="appShell">
      {!isPublicRoute && <TopBar />}
      <main className="appMain">{allowed || isPublicRoute ? children : null}</main>
      {!isPublicRoute && <TabBar />}
    </div>
  );
}
