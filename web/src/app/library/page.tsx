'use client';

import { Suspense, useEffect, useMemo, useRef, useState } from 'react';
import Link from 'next/link';
import { useSearchParams } from 'next/navigation';
import {
  Download,
  ExternalLink,
  MoreHorizontal,
  Search,
  Star,
  Trash2,
} from 'lucide-react';
import { NoteThumb } from '@/components/NoteThumb';
import { downloadTextFile, formatForNotebookLM, slugifyFilename } from '@/lib/exporters';
import { deleteNote, listNotes } from '@/lib/repository';
import { LIBRARY_FILTERS, type NoteRecord } from '@/lib/types';
import styles from './library.module.css';

function matchesFilter(note: NoteRecord, filter: string): boolean {
  if (filter === 'All') return true;
  const cat = note.category.toLowerCase();
  const target = filter.toLowerCase();
  if (target === 'recipes') return cat === 'recipe';
  if (target === 'trips') return cat === 'travel' || cat === 'trip';
  if (target === 'tech & tools')
    return cat === 'directory' || cat.includes('tech') || cat.includes('tool');
  if (target === 'productivity') return cat === 'productivity';
  if (target === 'tutorials') return cat === 'tutorial' || cat === 'educational';
  if (target === 'other') return cat !== 'recipe' && cat !== 'travel' && cat !== 'trip';
  return cat === target;
}

function LibraryInner() {
  const params = useSearchParams();
  const initialCat = params.get('category') || 'All';
  const shouldFocus = params.get('focus') === '1';
  const searchRef = useRef<HTMLInputElement>(null);

  const [notes, setNotes] = useState<NoteRecord[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [openMenuId, setOpenMenuId] = useState<string | null>(null);
  const [filter, setFilter] = useState<string>(
    LIBRARY_FILTERS.includes(initialCat as (typeof LIBRARY_FILTERS)[number]) ? initialCat : 'All'
  );

  useEffect(() => {
    listNotes()
      .then(setNotes)
      .finally(() => setLoading(false));
  }, []);

  useEffect(() => {
    if (shouldFocus) searchRef.current?.focus();
  }, [shouldFocus]);

  useEffect(() => {
    function closeMenu() {
      setOpenMenuId(null);
    }
    if (openMenuId) {
      window.addEventListener('click', closeMenu);
      return () => window.removeEventListener('click', closeMenu);
    }
  }, [openMenuId]);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return notes.filter((note) => {
      if (!matchesFilter(note, filter)) return false;
      if (!q) return true;
      return (
        note.title.toLowerCase().includes(q) ||
        note.summary.toLowerCase().includes(q) ||
        note.content_markdown.toLowerCase().includes(q) ||
        note.tags.some((t) => t.toLowerCase().includes(q))
      );
    });
  }, [notes, filter, search]);

  async function handleDelete(id: string, title: string) {
    setOpenMenuId(null);
    if (!window.confirm(`Delete "${title}"?`)) return;
    await deleteNote(id);
    setNotes((prev) => prev.filter((n) => n.id !== id));
  }

  function handleBulkNotebookLM() {
    if (filtered.length === 0) return;
    const bundle = filtered.map((n) => formatForNotebookLM(n)).join('\n\n====================\n\n');
    downloadTextFile(`pinchly-notebooklm-export-${filtered.length}.md`, bundle);
  }

  return (
    <div className={styles.page}>
      <header className={styles.header}>
        <div>
          <h1 className="pageTitle">Library</h1>
          <p className="pageSubtitle">
            {filtered.length} {filtered.length === 1 ? 'note' : 'notes'} saved
          </p>
        </div>
        {filtered.length > 0 && (
          <button
            type="button"
            onClick={handleBulkNotebookLM}
            className={styles.exportBtn}
            title="Download all visible notes for Google NotebookLM"
          >
            <Download size={15} />
            <span>Export Bundle</span>
          </button>
        )}
      </header>

      <div className={styles.controls}>
        <div className={styles.searchWrap}>
          <Search size={16} className={styles.searchIcon} />
          <input
            ref={searchRef}
            type="search"
            placeholder="Search notes or tags…"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className={styles.searchInput}
          />
        </div>

        <div className={styles.chips}>
          {LIBRARY_FILTERS.map((cat) => (
            <button
              key={cat}
              type="button"
              onClick={() => setFilter(cat)}
              className={`${styles.chip} ${filter === cat ? styles.chipActive : ''}`}
            >
              {cat}
            </button>
          ))}
        </div>
      </div>

      {loading ? (
        <div className={styles.empty}>Loading notes…</div>
      ) : filtered.length === 0 ? (
        <div className={styles.empty}>No notes match your filter yet.</div>
      ) : (
        <div className={styles.grid}>
          {filtered.map((note) => {
            const isMenuOpen = openMenuId === note.id;
            return (
              <div key={note.id} className={styles.card}>
                <Link href={`/note/${note.id}`} className={styles.cardLink}>
                  <div className={styles.thumbWrap}>
                    <NoteThumb
                      src={note.thumbnail_url}
                      category={note.category}
                      alt={note.title}
                    />
                  </div>
                  <div className={styles.cardBody}>
                    <div className={styles.cardTop}>
                      <span className={styles.catBadge}>{note.category}</span>
                      <span className={styles.platform}>{note.source_platform}</span>
                      {note.is_favourite && (
                        <Star size={13} className={styles.star} fill="currentColor" />
                      )}
                    </div>
                    <h2 className={styles.title}>{note.title}</h2>
                    {note.summary && <p className={styles.summary}>{note.summary}</p>}
                    {note.tags.length > 0 && (
                      <div className={styles.tags}>
                        {note.tags.slice(0, 3).map((t) => (
                          <span key={t} className={styles.tag}>
                            #{t}
                          </span>
                        ))}
                      </div>
                    )}
                  </div>
                </Link>

                <button
                  type="button"
                  onClick={(e) => {
                    e.stopPropagation();
                    setOpenMenuId(isMenuOpen ? null : note.id);
                  }}
                  className={styles.menuBtn}
                  aria-label="Note actions"
                >
                  <MoreHorizontal size={17} />
                </button>

                {isMenuOpen && (
                  <div
                    className={styles.menu}
                    onClick={(e) => e.stopPropagation()}
                  >
                    {note.source_url && (
                      <a
                        href={note.source_url}
                        target="_blank"
                        rel="noopener noreferrer"
                        className={styles.menuItem}
                        onClick={() => setOpenMenuId(null)}
                      >
                        <ExternalLink size={14} />
                        <span>Open Source</span>
                      </a>
                    )}
                    <button
                      type="button"
                      className={styles.menuItem}
                      onClick={() => {
                        downloadTextFile(
                          `${slugifyFilename(note.title)}.md`,
                          formatForNotebookLM(note)
                        );
                        setOpenMenuId(null);
                      }}
                    >
                      <Download size={14} />
                      <span>Export (.md)</span>
                    </button>
                    <button
                      type="button"
                      className={`${styles.menuItem} ${styles.menuDanger}`}
                      onClick={() => handleDelete(note.id, note.title)}
                    >
                      <Trash2 size={14} />
                      <span>Delete</span>
                    </button>
                  </div>
                )}
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}

export default function LibraryPage() {
  return (
    <Suspense fallback={<div style={{ padding: 24, color: 'var(--text-secondary)' }}>Loading library…</div>}>
      <LibraryInner />
    </Suspense>
  );
}
