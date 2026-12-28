'use client';

import { useEffect, useMemo, useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import {
  ArrowRight,
  Bookmark,
  ClipboardPaste,
  Compass,
  Cpu,
  GraduationCap,
  LogOut,
  Utensils,
  Zap,
} from 'lucide-react';
import { listNotes } from '@/lib/repository';
import { getSupabaseClient, isSupabaseConfigured } from '@/lib/supabase';
import type { NoteRecord } from '@/lib/types';
import {
  detectPlatform,
  extractAccompanyingText,
  extractFirstUrl,
  isValidWebUrl,
} from '@/lib/url-utils';
import styles from './home.module.css';

export default function HomePage() {
  const router = useRouter();
  const [urlInput, setUrlInput] = useState('');
  const [sharedCaption, setSharedCaption] = useState('');
  const [notes, setNotes] = useState<NoteRecord[]>([]);
  const [loading, setLoading] = useState(true);
  const [pasteNotice, setPasteNotice] = useState('');
  const [userEmail, setUserEmail] = useState('');

  useEffect(() => {
    let active = true;
    const client = getSupabaseClient();
    if (client) {
      client.auth.getUser().then(({ data }) => {
        if (active) setUserEmail(data.user?.email || '');
      });
    }
    listNotes()
      .then((data) => {
        if (active) setNotes(data);
      })
      .catch(() => {})
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, []);

  async function handleSignOut() {
    const client = getSupabaseClient();
    if (!client) return;
    await client.auth.signOut();
    router.replace('/login');
  }

  const isValid = isValidWebUrl(urlInput);
  const platform = isValid ? detectPlatform(urlInput) : null;

  const counts = useMemo(() => {
    const lower = (n: NoteRecord) => n.category.toLowerCase();
    return {
      recipes: notes.filter((n) => lower(n) === 'recipe').length,
      trips: notes.filter((n) => lower(n) === 'travel' || lower(n) === 'trip').length,
      tech: notes.filter(
        (n) => lower(n) === 'directory' || lower(n).includes('tech') || lower(n).includes('tool')
      ).length,
      productivity: notes.filter((n) => lower(n) === 'productivity').length,
      tutorials: notes.filter((n) => lower(n) === 'tutorial' || lower(n) === 'educational').length,
    };
  }, [notes]);

  async function handlePaste() {
    setPasteNotice('');
    try {
      const text = await navigator.clipboard.readText();
      if (!text.trim()) {
        setPasteNotice('Clipboard is empty.');
        return;
      }
      const foundUrl = extractFirstUrl(text);
      if (foundUrl && isValidWebUrl(foundUrl)) {
        setUrlInput(foundUrl);
        const extra = extractAccompanyingText(text, foundUrl);
        if (extra) setSharedCaption(extra);
      } else {
        setUrlInput(text.trim());
      }
    } catch {
      setPasteNotice('Clipboard blocked by browser — paste manually into the box.');
    }
  }

  function handleAnalyze(e: React.FormEvent) {
    e.preventDefault();
    if (!isValid) return;
    const params = new URLSearchParams({ url: urlInput.trim() });
    if (sharedCaption.trim()) params.set('caption', sharedCaption.trim());
    router.push(`/preview?${params.toString()}`);
  }

  const quickCards = [
    { label: 'Recipes', count: counts.recipes, filter: 'Recipes', icon: Utensils, tone: styles.toneRecipe },
    { label: 'Trips', count: counts.trips, filter: 'Trips', icon: Compass, tone: styles.toneTrip },
    { label: 'Tech & Tools', count: counts.tech, filter: 'Tech & Tools', icon: Cpu, tone: styles.toneTech },
    { label: 'Productivity', count: counts.productivity, filter: 'Productivity', icon: Zap, tone: styles.toneProd },
    { label: 'Tutorials', count: counts.tutorials, filter: 'Tutorials', icon: GraduationCap, tone: styles.toneTrip },
  ];

  return (
    <div className={styles.page}>
      <header className={styles.header}>
        <div>
          <h1 className="pageTitle">Pinchly</h1>
          <p className="pageSubtitle">Pinch the good stuff into structured notes.</p>
        </div>
        <div className={styles.headerActions}>
          {isSupabaseConfigured() && userEmail ? (
            <>
              <Link href="/settings" className={styles.profilePill} title={userEmail}>
                <span className={styles.avatar}>
                  {userEmail.charAt(0).toUpperCase()}
                </span>
                <span className={styles.profileName}>
                  {userEmail.split('@')[0]}
                </span>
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
            </>
          ) : (
            <span className={styles.syncPill}>
              {isSupabaseConfigured() ? 'Supabase Sync' : 'Local Mode'}
            </span>
          )}
        </div>
      </header>

      <form className={styles.captureCard} onSubmit={handleAnalyze}>
        <label htmlFor="pinchly-url" className={styles.captureLabel}>
          Paste a link to extract &amp; structure
        </label>
        <div className={styles.inputRow}>
          <input
            id="pinchly-url"
            type="url"
            inputMode="url"
            placeholder="https://youtube.com/... or any article"
            value={urlInput}
            onChange={(e) => setUrlInput(e.target.value)}
            className={styles.urlInput}
          />
          <button
            type="button"
            onClick={handlePaste}
            className={styles.pasteBtn}
            title="Smart paste from clipboard"
            aria-label="Paste from clipboard"
          >
            <ClipboardPaste size={18} />
          </button>
        </div>

        {pasteNotice && <p className={styles.notice}>{pasteNotice}</p>}

        <div className={styles.captureFooter}>
          <div className={styles.platformSlot}>
            {platform ? (
              <span className={styles.platformBadge}>{platform} detected</span>
            ) : (
              <span className={styles.hintText}>YouTube, Instagram, Web articles</span>
            )}
          </div>
          <button type="submit" disabled={!isValid} className={styles.analyzeBtn}>
            <span>Analyze</span>
            <ArrowRight size={16} />
          </button>
        </div>
      </form>

      <section className={styles.section}>
        <h2 className="sectionLabel">Collections</h2>
        <div className={styles.collectionsRow}>
          {quickCards.map(({ label, count, filter, icon: Icon, tone }) => (
            <Link
              key={label}
              href={`/library?category=${encodeURIComponent(filter)}`}
              className={styles.collectionCard}
            >
              <span className={`${styles.iconChip} ${tone}`}>
                <Icon size={18} />
              </span>
              <span className={styles.collectionCount}>{count}</span>
              <span className={styles.collectionName}>{label}</span>
            </Link>
          ))}
        </div>
      </section>

      <section className={styles.section}>
        <div className={styles.sectionHeader}>
          <h2 className="sectionLabel">Recent Notes</h2>
          {notes.length > 0 && (
            <Link href="/library" className={styles.seeAll}>
              See all
            </Link>
          )}
        </div>

        {loading ? (
          <div className={styles.emptyCard}>Loading your library…</div>
        ) : notes.length === 0 ? (
          <div className={styles.emptyCard}>
            <Bookmark size={22} className={styles.emptyIcon} />
            <p className={styles.emptyTitle}>No saved notes yet</p>
            <p className={styles.emptyText}>
              Paste any YouTube, recipe, travel, or article link above to create your first structured note.
            </p>
          </div>
        ) : (
          <div className={styles.listCard}>
            {notes.slice(0, 6).map((note) => (
              <Link key={note.id} href={`/note/${note.id}`} className={styles.noteRow}>
                <div className={styles.noteBody}>
                  <span className={styles.noteTitle}>{note.title}</span>
                  <span className={styles.noteMeta}>
                    {note.category} · {note.source_platform}
                  </span>
                </div>
                <ArrowRight size={15} className={styles.chevron} />
              </Link>
            ))}
          </div>
        )}
      </section>
    </div>
  );
}
