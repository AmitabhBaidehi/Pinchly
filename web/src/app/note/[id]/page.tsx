'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { useParams, useRouter } from 'next/navigation';
import {
  ArrowLeft,
  ArrowUpRight,
  Copy,
  Download,
  ExternalLink,
  Loader2,
  RefreshCw,
  Send,
  Sparkles,
  Star,
  Trash2,
} from 'lucide-react';
import { NoteThumb } from '@/components/NoteThumb';
import { authedFetch } from '@/lib/auth-fetch';
import {
  copyForOneNote,
  downloadTextFile,
  formatForNotebookLM,
  slugifyFilename,
} from '@/lib/exporters';
import { deleteNote, getNoteById, upsertNote } from '@/lib/repository';
import { syncSettingsFromCloud } from '@/lib/settings';
import type { NoteRecord, NoteSchema } from '@/lib/types';
import styles from './detail.module.css';

export default function NoteDetailPage() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const [note, setNote] = useState<NoteRecord | null>(null);
  const [loading, setLoading] = useState(true);
  const [toast, setToast] = useState('');
  const [exportingNotion, setExportingNotion] = useState(false);
  const [runningWorker, setRunningWorker] = useState(false);
  const [workerProgress, setWorkerProgress] = useState(0);
  const [workerStage, setWorkerStage] = useState('');
  const [refreshing, setRefreshing] = useState(false);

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
    const settings = await syncSettingsFromCloud();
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

  async function handleRefreshNote() {
    if (!note) return;
    setRefreshing(true);
    try {
      const latest = await getNoteById(note.id);
      if (latest) {
        setNote(latest);
        flash(
          latest.updated_at !== note.updated_at
            ? 'Note refreshed with latest updates!'
            : 'Already up to date.'
        );
      }
    } catch {
      flash('Could not refresh note.');
    } finally {
      setRefreshing(false);
    }
  }

  async function handleDeepExtract() {
    if (!note || !note.source_url) return;
    setRunningWorker(true);
    setWorkerProgress(6);
    setWorkerStage('Starting worker…');

    const startTime = Date.now();
    const progressTimer = setInterval(() => {
      const elapsedSec = (Date.now() - startTime) / 1000;
      const pct = Math.min(92, Math.round(8 + (elapsedSec / 95) * 84));
      setWorkerProgress((prev) => (pct > prev ? pct : prev));
      if (elapsedSec < 12) setWorkerStage('Starting worker…');
      else if (elapsedSec < 28) setWorkerStage('Downloading reel…');
      else if (elapsedSec < 62) setWorkerStage('Analyzing video & audio…');
      else if (elapsedSec < 82) setWorkerStage('Searching repo & tool links…');
      else setWorkerStage('Saving note…');
    }, 600);

    try {
      const settings = await syncSettingsFromCloud();
      const res = await authedFetch('/api/worker/reel', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          noteId: note.id,
          url: note.source_url,
          language: settings.language || 'English',
        }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || 'Could not start video worker.');

      // Poll Supabase up to 30 times (every 5s = 2.5 min)
      for (let i = 0; i < 30; i++) {
        await new Promise((r) => setTimeout(r, 5000));
        const latest = await getNoteById(note.id);
        if (!latest) break;
        if (latest.updated_at !== note.updated_at && latest.ai_provider === 'gemini-video-worker') {
          clearInterval(progressTimer);
          setWorkerProgress(100);
          setWorkerStage('Done!');
          setNote(latest);
          flash('Done! Extracted full video text, prompts & verified links.');
          setTimeout(() => {
            setRunningWorker(false);
            setWorkerProgress(0);
            setWorkerStage('');
          }, 1200);
          return;
        }
        if (latest.extraction_status === 'loginRequired' && latest.updated_at !== note.updated_at) {
          clearInterval(progressTimer);
          setNote(latest);
          flash('Meta blocked automatic download for this Reel.');
          setRunningWorker(false);
          setWorkerProgress(0);
          setWorkerStage('');
          return;
        }
      }
      flash('Still processing — tap Refresh in a moment.');
    } catch (err) {
      flash(err instanceof Error ? err.message : 'Deep extract failed.');
    } finally {
      clearInterval(progressTimer);
      setRunningWorker(false);
      setTimeout(() => {
        setWorkerProgress(0);
        setWorkerStage('');
      }, 1200);
    }
  }

  async function handleDelete() {
    if (!note) return;
    if (!window.confirm(`Delete "${note.title}"?`)) return;
    await deleteNote(note.id);
    router.replace('/library');
  }

  if (loading) return <div className={styles.empty}>Loading note…</div>;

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

  const savedDate = new Date(note.created_at).toLocaleDateString(undefined, {
    month: 'short',
    day: 'numeric',
    year: 'numeric',
  });

  return (
    <div className={styles.page}>
      <div className={styles.topBar}>
        <Link href="/library" className={styles.backBtn}>
          <ArrowLeft size={17} />
          <span>Library</span>
        </Link>
        <div className={styles.topActions}>
          <button
            type="button"
            onClick={toggleFavourite}
            className={`${styles.iconBtn} ${note.is_favourite ? styles.favActive : ''}`}
            aria-label="Toggle favourite"
          >
            <Star size={17} fill={note.is_favourite ? 'currentColor' : 'none'} />
          </button>
          <button
            type="button"
            onClick={handleDelete}
            className={styles.iconBtn}
            aria-label="Delete note"
          >
            <Trash2 size={17} />
          </button>
        </div>
      </div>

      {toast && <div className={styles.toast}>{toast}</div>}

      <article className={styles.card}>
        <div className={styles.heroWrap}>
          <NoteThumb
            src={note.thumbnail_url}
            category={note.category}
            alt={note.title}
          />
          <div className={styles.heroScrim} />
          <div className={styles.heroOverlay}>
            <span className={styles.catBadge}>{note.category}</span>
            <h1 className={styles.title}>{note.title}</h1>
          </div>
        </div>

        <div className={styles.body}>
          {/* 2-Column Metadata Key-Value Grid */}
          <dl className={styles.metaGrid}>
            <div className={styles.metaCell}>
              <dt>Category</dt>
              <dd>{note.category}</dd>
            </div>
            <div className={styles.metaCell}>
              <dt>Platform</dt>
              <dd>{note.source_platform}</dd>
            </div>
            <div className={styles.metaCell}>
              <dt>Processed By</dt>
              <dd>{note.ai_provider || 'auto'}</dd>
            </div>
            <div className={styles.metaCell}>
              <dt>Saved</dt>
              <dd>{savedDate}</dd>
            </div>
          </dl>

          {note.summary && <p className={styles.summary}>{note.summary}</p>}

          {note.source_url && (
            <div className={styles.sourceActionRow}>
              <a
                href={note.source_url}
                target="_blank"
                rel="noopener noreferrer"
                className={styles.sourceLink}
              >
                <span>Open original source</span>
                <ExternalLink size={14} />
              </a>
              {(note.source_platform === 'Facebook' || note.source_platform === 'Instagram') && (
                <div className={styles.workerControls}>
                  <button
                    type="button"
                    onClick={handleDeepExtract}
                    disabled={runningWorker}
                    className={styles.deepExtractBtn}
                  >
                    {runningWorker && (
                      <span
                        className={styles.deepExtractFill}
                        style={{ width: `${workerProgress}%` }}
                        aria-hidden="true"
                      />
                    )}
                    <span className={styles.deepExtractContent}>
                      {runningWorker ? (
                        <Loader2 size={14} className={styles.spinner} />
                      ) : (
                        <Sparkles size={14} />
                      )}
                      <span>
                        {runningWorker
                          ? `${workerStage || 'Extracting…'} ${workerProgress}%`
                          : 'Deep Extract Video'}
                      </span>
                    </span>
                  </button>
                  <button
                    type="button"
                    onClick={handleRefreshNote}
                    disabled={refreshing}
                    className={styles.refreshNoteBtn}
                    title="Refresh note"
                    aria-label="Refresh note"
                  >
                    <RefreshCw size={14} className={refreshing ? styles.spinner : ''} />
                    <span>Refresh</span>
                  </button>
                </div>
              )}
            </div>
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

              {schema.prompts && schema.prompts.length > 0 && (
                <section className={styles.section}>
                  <h2>Prompts &amp; Templates</h2>
                  <div className={styles.promptList}>
                    {schema.prompts.map((p, i) => (
                      <div key={i} className={styles.promptBox}>
                        <div className={styles.promptHead}>
                          <span>{p.title || `Prompt ${i + 1}`}</span>
                          <button
                            type="button"
                            className={styles.copyPromptBtn}
                            onClick={async () => {
                              try {
                                await navigator.clipboard.writeText(p.content);
                                flash('Prompt copied!');
                              } catch {
                                flash('Could not copy prompt.');
                              }
                            }}
                          >
                            <Copy size={13} />
                            <span>Copy</span>
                          </button>
                        </div>
                        <pre className={styles.promptCode}>{p.content}</pre>
                      </div>
                    ))}
                  </div>
                </section>
              )}

              {schema.resources && schema.resources.length > 0 && (
                <section className={styles.section}>
                  <h2>Tools, Repos &amp; Links</h2>
                  <div className={styles.resourceList}>
                    {schema.resources.map((r, i) => {
                      const hasUrl = Boolean(r.url && /^https?:\/\//i.test(r.url));
                      return hasUrl ? (
                        <a
                          key={i}
                          href={r.url}
                          target="_blank"
                          rel="noopener noreferrer"
                          className={styles.resourceItem}
                        >
                          <div className={styles.resourceMain}>
                            <span className={styles.resourceName}>{r.name}</span>
                            {r.type && <span className={styles.resourceType}>{r.type}</span>}
                            {r.note && <p className={styles.resourceNote}>{r.note}</p>}
                          </div>
                          <ExternalLink size={14} className={styles.resourceIcon} />
                        </a>
                      ) : (
                        <div key={i} className={styles.resourceItem}>
                          <div className={styles.resourceMain}>
                            <span className={styles.resourceName}>{r.name}</span>
                            {r.type && <span className={styles.resourceType}>{r.type}</span>}
                            {r.note && <p className={styles.resourceNote}>{r.note}</p>}
                          </div>
                        </div>
                      );
                    })}
                  </div>
                </section>
              )}

              {schema.actionableNextStep && (
                <section className={styles.nextStep}>
                  <div className={styles.nextStepHead}>
                    <ArrowUpRight size={16} />
                    <span>Next Step</span>
                  </div>
                  <p>{schema.actionableNextStep}</p>
                  {(() => {
                    const urlInText = schema.actionableNextStep.match(/https?:\/\/[^\s)]+/i)?.[0];
                    const targetUrl = schema.actionableUrl || urlInText || note.source_url;
                    if (!targetUrl || !/^https?:\/\//i.test(targetUrl)) return null;
                    let label = 'Open link';
                    try {
                      label = `Open ${new URL(targetUrl).hostname.replace(/^www\./, '')}`;
                    } catch {
                      // keep default
                    }
                    return (
                      <a
                        href={targetUrl}
                        target="_blank"
                        rel="noopener noreferrer"
                        className={styles.nextStepLink}
                      >
                        <span>{schema.actionableUrl || urlInText ? label : 'Open source'}</span>
                        <ExternalLink size={14} />
                      </a>
                    );
                  })()}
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
        <h2 className="sectionLabel">Export</h2>
        <div className={styles.exportGrid}>
          <button type="button" onClick={handleNotebookLMDownload} className={styles.exportBtn}>
            <Download size={16} />
            <span>NotebookLM</span>
          </button>
          <button type="button" onClick={handleOneNoteCopy} className={styles.exportBtn}>
            <Copy size={16} />
            <span>OneNote</span>
          </button>
          <button
            type="button"
            onClick={handleNotionExport}
            disabled={exportingNotion}
            className={`${styles.exportBtn} ${styles.exportPrimary}`}
          >
            <Send size={16} />
            <span>{exportingNotion ? 'Sending…' : 'Notion'}</span>
          </button>
        </div>
      </section>
    </div>
  );
}
