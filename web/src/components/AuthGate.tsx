'use client';

import { useEffect, useState } from 'react';
import { usePathname, useRouter } from 'next/navigation';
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

    async function verify() {
      const { data: sessionData } = await client!.auth.getSession();
      const session = sessionData.session;

      if (!session) {
        if (active) {
          if (isLoginRoute) {
            setAllowed(true);
          } else {
            setAllowed(false);
            router.replace('/login');
          }
          setChecking(false);
        }
        return;
      }

      // Enforce MFA (Authenticator app) if the user has enrolled a verified TOTP factor
      const { data: aalData } = await client!.auth.mfa.getAuthenticatorAssuranceLevel();
      const needsMfa =
        aalData?.nextLevel === 'aal2' && aalData?.currentLevel !== 'aal2';

      if (needsMfa && !isLoginRoute) {
        if (active) {
          setAllowed(false);
          router.replace('/login?mfa=1');
          setChecking(false);
        }
        return;
      }

      if (active) {
        if (isLoginRoute && !needsMfa) {
          router.replace('/');
        } else {
          setAllowed(true);
        }
        setChecking(false);
      }
    }

    verify();

    const { data: sub } = client.auth.onAuthStateChange(() => {
      verify();
    });

    return () => {
      active = false;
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
