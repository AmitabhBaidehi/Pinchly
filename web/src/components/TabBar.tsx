'use client';

import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { Folder, Home, Settings } from 'lucide-react';
import styles from './TabBar.module.css';

const TABS = [
  { href: '/', label: 'Home', icon: Home },
  { href: '/library', label: 'Library', icon: Folder },
  { href: '/settings', label: 'Settings', icon: Settings },
];

export function TabBar() {
  const pathname = usePathname();

  return (
    <nav className={styles.nav} aria-label="Main navigation">
      <div className={styles.inner}>
        {TABS.map(({ href, label, icon: Icon }) => {
          const isActive =
            href === '/'
              ? pathname === '/' || pathname.startsWith('/preview')
              : pathname.startsWith(href) || (href === '/library' && pathname.startsWith('/note'));
          return (
            <Link
              key={href}
              href={href}
              className={`${styles.tab} ${isActive ? styles.active : ''}`}
            >
              <Icon size={22} strokeWidth={isActive ? 2.2 : 1.75} />
              <span>{label}</span>
            </Link>
          );
        })}
      </div>
    </nav>
  );
}
