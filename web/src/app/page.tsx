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
  Moon,
  Sparkles,
  Sun,
  Utensils,
  Zap,
} from 'lucide-react';
import { NoteThumb } from '@/components/NoteThumb';
import { useTheme } from '@/components/ThemeProvider';
import { listNotes } from '@/lib/repository';
import { getSupabaseClient, isSupabaseConfigured } from '@/lib/supabase';
import type { NoteRecord } from '@/lib/types';
import {
  extractAccompanyingText,
  extractFirstUrl,
  isValidWebUrl,
} from '@/lib/url-utils';
import styles from './home.module.css';

export default function HomePage() {
  const router = useRouter();
  const { theme, toggleTheme } = useTheme();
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

  const isValid = isValidWebUrl(urlInput);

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
      setPasteNotice('Clipboard blocked — paste directly into the field.');
    }
  }

  function handleAnalyze(e: React.FormEvent) {
    e.preventDefault();
    if (!isValid) return;
    const params = new URLSearchParams({ url: urlInput.trim() });
    if (sharedCaption.trim()) params.set('caption', sharedCaption.trim());
    router.push(`/preview?${params.toString()}`);
  }

  async function handleSignOut() {
    const client = getSupabaseClient();
    if (!client) return;
    await client.auth.signOut();
    router.replace('/login');
  }

  const collections = [
    { label: 'Recipes', count: counts.recipes, filter: 'Recipes', icon: Utensils, tone: styles.toneRecipe },
    { label: 'Trips', count: counts.trips, filter: 'Trips', icon: Compass, tone: styles.toneTrip },
    { label: 'Tech & Tools', count: counts.tech, filter: 'Tech & Tools', icon: Cpu, tone: styles.toneTech },
    { label: 'Productivity', count: counts.productivity, filter: 'Productivity', icon: Zap, tone: styles.toneProd },
    { label: 'Tutorials', count: counts.tutorials, filter: 'Tutorials', icon: GraduationCap, tone: styles.toneTrip },
  ];

  return (
    <div className={styles.page}>
      {/* Compact mobile-only header with theme toggle & sign out */}
      <div className={styles.mobileBar}>
        <div className={styles.mobileBrandWrap}>
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src="/pinchly-icon.png" alt="Pinchly" className={styles.mobileLogo} />
          <span className={styles.mobileBrand}>Pinchly</span>
        </div>
        <div className={styles.mobileActions}>
          <button
            type="button"
            onClick={toggleTheme}
            className={styles.mobileIconBtn}
            aria-label="Toggle theme"
          >
            {theme === 'dark' ? <Sun size={17} /> : <Moon size={17} />}
          </button>
          {isSupabaseConfigured() && userEmail && (
            <button
              type="button"
              onClick={handleSignOut}
              className={styles.mobileIconBtn}
              aria-label="Sign out"
            >
              <LogOut size={16} />
            </button>
          )}
        </div>
      </div>

      {/* Hero Section */}
      <section className={styles.hero}>
        <h1 className={styles.heroTitle}>Save links. Read structured notes.</h1>
        <p className={styles.heroSubtitle}>
          Paste a YouTube video, article, or post URL to extract and organize its key takeaways.
        </p>

        <form className={styles.captureCard} onSubmit={handleAnalyze}>
          <div className={styles.inputRow}>
            <input
              id="pinchly-url"
              type="url"
              inputMode="url"
              placeholder="Paste a link to analyze…"
              value={urlInput}
              onChange={(e) => setUrlInput(e.target.value)}
              className={styles.urlInput}
              aria-label="URL to analyze"
            />
            <button
              type="button"
              onClick={handlePaste}
              className={styles.pasteBtn}
              title="Paste from clipboard"
              aria-label="Paste from clipboard"
            >
              <ClipboardPaste size={18} />
            </button>
            <button
              type="submit"
              disabled={!isValid}
              className={styles.analyzeBtn}
              aria-label="Analyze link"
            >
              <Sparkles size={16} />
              <span className={styles.analyzeLabel}>Analyze</span>
            </button>
          </div>
          {pasteNotice && <p className={styles.notice}>{pasteNotice}</p>}
        </form>
      </section>

      {/* Bento Collections Grid */}
      <section className={styles.section}>
        <div className={styles.sectionHead}>
          <h2 className="sectionLabel">Collections</h2>
        </div>
        <div className={styles.bentoGrid}>
          {collections.map(({ label, count, filter, icon: Icon, tone }) => (
            <Link
              key={label}
              href={`/library?category=${encodeURIComponent(filter)}`}
              className={styles.collectionCard}
            >
              <div className={styles.collectionTop}>
                <span className={`${styles.iconWell} ${tone}`}>
                  <Icon size={18} />
                </span>
                <span className={styles.countBadge}>{count}</span>
              </div>
              <span className={styles.collectionName}>{label}</span>
            </Link>
          ))}
        </div>
      </section>

      {/* Recent Pinches with Real Cover Thumbnails */}
      <section className={styles.section}>
        <div className={styles.sectionHead}>
          <h2 className="sectionLabel">Recent Pinches</h2>
          {notes.length > 0 && (
            <Link href="/library" className={styles.seeAll}>
              View library <ArrowRight size={14} />
            </Link>
          )}
        </div>

        {loading ? (
          <div className={styles.emptyCard}>Loading your notes…</div>
        ) : notes.length === 0 ? (
          <div className={styles.emptyCard}>
            <Bookmark size={22} className={styles.emptyIcon} />
            <p className={styles.emptyTitle}>Your library is empty</p>
            <p className={styles.emptyText}>
              Paste a link above to save your first structured note.
            </p>
          </div>
        ) : (
          <div className={styles.recentGrid}>
            {notes.slice(0, 6).map((note) => (
              <Link key={note.id} href={`/note/${note.id}`} className={styles.recentCard}>
                <div className={styles.thumbWrap}>
                  <NoteThumb
                    src={note.thumbnail_url}
                    category={note.category}
                    alt={note.title}
                  />
                </div>
                <div className={styles.recentBody}>
                  <span className={styles.recentMeta}>
                    {note.category} · {note.source_platform}
                  </span>
                  <h3 className={styles.recentTitle}>{note.title}</h3>
                </div>
              </Link>
            ))}
          </div>
        )}
      </section>
    </div>
  );
}
