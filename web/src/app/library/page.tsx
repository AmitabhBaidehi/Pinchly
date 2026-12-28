'use client';

import { Suspense, useEffect, useMemo, useState } from 'react';
import Link from 'next/link';
import { useSearchParams } from 'next/navigation';
import { Download, Search, Star, Trash2 } from 'lucide-react';
import { downloadTextFile, formatForNotebookLM } from '@/lib/exporters';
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

  const [notes, setNotes] = useState<NoteRecord[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [filter, setFilter] = useState<string>(
    LIBRARY_FILTERS.includes(initialCat as (typeof LIBRARY_FILTERS)[number]) ? initialCat : 'All'
  );

  async function refresh() {
    setLoading(true);
    try {
      setNotes(await listNotes());
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    refresh();
  }, []);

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
            {filtered.length} {filtered.length === 1 ? 'note' : 'notes'}
          </p>
        </div>
        {filtered.length > 0 && (
          <button
            type="button"
            onClick={handleBulkNotebookLM}
            className={styles.exportBtn}
            title="Download all visible notes as one Markdown bundle for Google NotebookLM"
          >
            <Download size={15} />
            <span>NotebookLM</span>
          </button>
        )}
      </header>

      <div className={styles.searchWrap}>
        <Search size={17} className={styles.searchIcon} />
        <input
          type="search"
          placeholder="Search titles, content, or tags…"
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

      {loading ? (
        <div className={styles.empty}>Loading notes…</div>
      ) : filtered.length === 0 ? (
        <div className={styles.empty}>No notes match your filter yet.</div>
      ) : (
        <div className={styles.list}>
          {filtered.map((note) => (
            <div key={note.id} className={styles.card}>
              <Link href={`/note/${note.id}`} className={styles.cardLink}>
                <div className={styles.cardTop}>
                  <span className={styles.catBadge}>{note.category}</span>
                  <span className={styles.platform}>{note.source_platform}</span>
                  {note.is_favourite && <Star size={14} className={styles.star} fill="currentColor" />}
                </div>
                <h2 className={styles.title}>{note.title}</h2>
                {note.summary && <p className={styles.summary}>{note.summary}</p>}
                {note.tags.length > 0 && (
                  <div className={styles.tags}>
                    {note.tags.slice(0, 4).map((t) => (
                      <span key={t} className={styles.tag}>
                        #{t}
                      </span>
                    ))}
                  </div>
                )}
              </Link>
              <button
                type="button"
                onClick={() => handleDelete(note.id, note.title)}
                className={styles.deleteBtn}
                aria-label={`Delete ${note.title}`}
              >
                <Trash2 size={16} />
              </button>
            </div>
          ))}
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
