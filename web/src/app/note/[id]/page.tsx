'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { useParams, useRouter } from 'next/navigation';
import {
  ArrowLeft,
  Copy,
  Download,
  ExternalLink,
  Send,
  Star,
  Trash2,
} from 'lucide-react';
import {
  copyForOneNote,
  downloadTextFile,
  formatForNotebookLM,
  slugifyFilename,
} from '@/lib/exporters';
import { authedFetch } from '@/lib/auth-fetch';
import { deleteNote, getNoteById, upsertNote } from '@/lib/repository';
import { loadSettings } from '@/lib/settings';
import type { NoteRecord, NoteSchema } from '@/lib/types';
import styles from './detail.module.css';

export default function NoteDetailPage() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const [note, setNote] = useState<NoteRecord | null>(null);
  const [loading, setLoading] = useState(true);
  const [toast, setToast] = useState('');
  const [exportingNotion, setExportingNotion] = useState(false);

  useEffect(() => {
    let active = true;
    getNoteById(id)
      .then((res) => {
        if (active) setNote(res);
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, [id]);

  function flash(msg: string) {
    setToast(msg);
    setTimeout(() => setToast(''), 5000);
  }

  async function toggleFavourite() {
    if (!note) return;
    const updated = await upsertNote({ ...note, is_favourite: !note.is_favourite });
    setNote(updated);
  }

  async function handleOneNoteCopy() {
    if (!note) return;
    try {
      await copyForOneNote(note);
      flash('Copied! Paste straight into OneNote or Google Docs.');
    } catch (err) {
      flash(err instanceof Error ? err.message : 'Copy failed — try again.');
    }
  }

  function handleNotebookLMDownload() {
    if (!note) return;
    downloadTextFile(`${slugifyFilename(note.title)}.md`, formatForNotebookLM(note));
    flash('Downloaded Markdown file ready for Google NotebookLM.');
  }

  async function handleNotionExport() {
    if (!note) return;
    const settings = loadSettings();
    if (!settings.notionToken || !settings.notionDatabaseId) {
      flash('Add your Notion token & Database ID in Settings first.');
      return;
    }
    setExportingNotion(true);
    try {
      const res = await authedFetch('/api/export/notion', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          notionToken: settings.notionToken,
          databaseId: settings.notionDatabaseId,
          note,
        }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || 'Notion export failed.');
      flash('Sent to Notion! Check your Pinchly Notes table.');
    } catch (err) {
      flash(err instanceof Error ? err.message : 'Notion export failed.');
    } finally {
      setExportingNotion(false);
    }
  }

  async function handleDelete() {
    if (!note) return;
    if (!window.confirm(`Delete "${note.title}"?`)) return;
    await deleteNote(note.id);
    router.replace('/library');
  }

  if (loading) {
    return <div className={styles.empty}>Loading note…</div>;
  }

  if (!note) {
    return (
      <div className={styles.empty}>
        <p>Note not found.</p>
        <Link href="/library" className={styles.backLink}>
          Back to Library
        </Link>
      </div>
    );
  }

  const schema =
    note.content_json && typeof note.content_json === 'object' && 'sections' in note.content_json
      ? (note.content_json as NoteSchema)
      : null;

  return (
    <div className={styles.page}>
      <div className={styles.topBar}>
        <Link href="/library" className={styles.backBtn}>
          <ArrowLeft size={18} />
          <span>Library</span>
        </Link>
        <div className={styles.topActions}>
          <button
            type="button"
            onClick={toggleFavourite}
            className={`${styles.iconBtn} ${note.is_favourite ? styles.favActive : ''}`}
            aria-label="Toggle favourite"
          >
            <Star size={18} fill={note.is_favourite ? 'currentColor' : 'none'} />
          </button>
          <button
            type="button"
            onClick={handleDelete}
            className={styles.iconBtn}
            aria-label="Delete note"
          >
            <Trash2 size={18} />
          </button>
        </div>
      </div>

      {toast && <div className={styles.toast}>{toast}</div>}

      <article className={styles.card}>
        {note.thumbnail_url && (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={note.thumbnail_url} alt="" className={styles.cover} />
        )}
        <div className={styles.body}>
          <div className={styles.badges}>
            <span className={styles.badge}>{note.category}</span>
            <span className={styles.badgeMuted}>{note.source_platform}</span>
            <span className={styles.badgeMuted}>{note.ai_provider}</span>
          </div>

          <h1 className={styles.title}>{note.title}</h1>
          {note.summary && <p className={styles.summary}>{note.summary}</p>}

          {note.source_url && (
            <a
              href={note.source_url}
              target="_blank"
              rel="noopener noreferrer"
              className={styles.sourceLink}
            >
              <span>Open original source</span>
              <ExternalLink size={14} />
            </a>
          )}

          {schema ? (
            <>
              {schema.keyTakeaways?.length > 0 && (
                <section className={styles.section}>
                  <h2>Key Takeaways</h2>
                  <ul>
                    {schema.keyTakeaways.map((item, i) => (
                      <li key={i}>{item}</li>
                    ))}
                  </ul>
                </section>
              )}

              {schema.sections?.map((sec, i) => (
                <section key={i} className={styles.section}>
                  <h2>{sec.heading}</h2>
                  <ul>
                    {sec.items.map((item, j) => (
                      <li key={j}>{item}</li>
                    ))}
                  </ul>
                </section>
              ))}

              {schema.actionableNextStep && (
                <section className={styles.nextStep}>
                  <strong>Next step:</strong> {schema.actionableNextStep}
                </section>
              )}
            </>
          ) : (
            <pre className={styles.markdown}>{note.content_markdown}</pre>
          )}

          {note.tags.length > 0 && (
            <div className={styles.tags}>
              {note.tags.map((t) => (
                <span key={t} className={styles.tag}>
                  #{t}
                </span>
              ))}
            </div>
          )}
        </div>
      </article>

      <section className={styles.exportCard}>
        <h2 className="sectionLabel">Export To</h2>
        <div className={styles.exportGrid}>
          <button type="button" onClick={handleNotebookLMDownload} className={styles.exportBtn}>
            <Download size={16} />
            <span>NotebookLM (.md)</span>
          </button>
          <button type="button" onClick={handleOneNoteCopy} className={styles.exportBtn}>
            <Copy size={16} />
            <span>Copy for OneNote</span>
          </button>
          <button
            type="button"
            onClick={handleNotionExport}
            disabled={exportingNotion}
            className={styles.exportBtn}
          >
            <Send size={16} />
            <span>{exportingNotion ? 'Sending…' : 'Send to Notion'}</span>
          </button>
        </div>
      </section>
    </div>
  );
}
