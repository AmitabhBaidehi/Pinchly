'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import { LogOut, Moon, Search, Sun } from 'lucide-react';
import { getSupabaseClient, isSupabaseConfigured } from '@/lib/supabase';
import { useTheme } from './ThemeProvider';
import styles from './TopBar.module.css';

const NAV_LINKS = [
  { href: '/', label: 'Home' },
  { href: '/library', label: 'Library' },
  { href: '/settings', label: 'Settings' },
];

export function TopBar() {
  const pathname = usePathname();
  const router = useRouter();
  const { theme, toggleTheme } = useTheme();
  const [userEmail, setUserEmail] = useState('');

  useEffect(() => {
    let active = true;
    const client = getSupabaseClient();
    if (!client) return;
    client.auth.getUser().then(({ data }) => {
      if (active) setUserEmail(data.user?.email || '');
    });
    return () => {
      active = false;
    };
  }, [pathname]);

  async function handleSignOut() {
    const client = getSupabaseClient();
    if (!client) return;
    await client.auth.signOut();
    router.replace('/login');
  }

  return (
    <header className={styles.header}>
      <div className={styles.inner}>
        <div className={styles.left}>
          <Link href="/" className={styles.brand}>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src="/pinchly-icon.png" alt="Pinchly" className={styles.logoImg} />
            <span className={styles.brandText}>Pinchly</span>
          </Link>

          <nav className={styles.nav} aria-label="Primary navigation">
            {NAV_LINKS.map(({ href, label }) => {
              const isActive =
                href === '/'
                  ? pathname === '/' || pathname.startsWith('/preview')
                  : pathname.startsWith(href) ||
                    (href === '/library' && pathname.startsWith('/note'));
              return (
                <Link
                  key={href}
                  href={href}
                  className={`${styles.navLink} ${isActive ? styles.active : ''}`}
                >
                  {label}
                </Link>
              );
            })}
          </nav>
        </div>

        <div className={styles.right}>
          <Link
            href="/library?focus=1"
            className={styles.searchTrigger}
            aria-label="Search library"
          >
            <Search size={15} />
            <span>Search</span>
          </Link>

          <button
            type="button"
            onClick={toggleTheme}
            className={styles.iconBtn}
            title={theme === 'dark' ? 'Switch to Soft Light' : 'Switch to Hyper Dark'}
            aria-label="Toggle theme"
          >
            {theme === 'dark' ? <Sun size={17} /> : <Moon size={17} />}
          </button>

          {isSupabaseConfigured() && userEmail && (
            <div className={styles.userGroup}>
              <Link href="/settings" className={styles.avatar} title={userEmail}>
                {userEmail.charAt(0).toUpperCase()}
              </Link>
              <button
                type="button"
                onClick={handleSignOut}
                className={styles.logoutBtn}
                title="Sign out"
                aria-label="Sign out"
              >
                <LogOut size={16} />
              </button>
            </div>
          )}
        </div>
      </div>
    </header>
  );
}
