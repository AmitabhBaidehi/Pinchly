'use client';

import { Suspense, useEffect, useState } from 'react';
import Link from 'next/link';
import { useRouter, useSearchParams } from 'next/navigation';
import { AlertTriangle, ArrowLeft, Check, Loader2, Sparkles } from 'lucide-react';
import { authedFetch } from '@/lib/auth-fetch';
import { schemaToMarkdown } from '@/lib/exporters';
import { findNoteByNormalizedUrl, upsertNote } from '@/lib/repository';
import { loadSettings, saveSettingsWithCloud, syncSettingsFromCloud } from '@/lib/settings';
import {
  NOTE_CATEGORIES,
  type ExtractedContent,
  type NoteCategory,
  type NoteRecord,
  type NoteSchema,
} from '@/lib/types';
import { normalizeUrl } from '@/lib/url-utils';
import styles from './preview.module.css';

function PreviewInner() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const initialUrl = searchParams.get('url') || '';
  const initialCaption = searchParams.get('caption') || '';

  const [url] = useState(initialUrl);
  const [extracting, setExtracting] = useState(true);
  const [extracted, setExtracted] = useState<ExtractedContent | null>(null);
  const [duplicate, setDuplicate] = useState<NoteRecord | null>(null);
  const [userNotes, setUserNotes] = useState(initialCaption);
  const [category, setCategory] = useState<NoteCategory | ''>('');
  const [generating, setGenerating] = useState(false);
  const [saving, setSaving] = useState(false);
  const [schema, setSchema] = useState<NoteSchema | null>(null);
  const [usedProvider, setUsedProvider] = useState('');
  const [fallbackNote, setFallbackNote] = useState('');
  const [error, setError] = useState('');

  useEffect(() => {
    if (!initialUrl) {
      setExtracting(false);
      setError('No URL provided.');
      return;
    }

    let active = true;
    const norm = normalizeUrl(initialUrl);

    findNoteByNormalizedUrl(norm)
      .then((found) => {
        if (active && found) setDuplicate(found);
      })
      .catch(() => {});

    syncSettingsFromCloud()
      .then((settings) =>
        authedFetch('/api/extract', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            url: initialUrl,
            sharedDescription: initialCaption,
            metaAccessToken: settings.metaAccessToken || undefined,
          }),
        })
      )
      .then(async (res) => {
        const data = await res.json();
        if (!res.ok) throw new Error(data.error || 'Extraction failed.');
        if (active) setExtracted(data as ExtractedContent);
      })
      .catch((err) => {
        if (active) setError(err instanceof Error ? err.message : 'Extraction failed.');
      })
      .finally(() => {
        if (active) setExtracting(false);
      });

    return () => {
      active = false;
    };
  }, [initialUrl, initialCaption]);

  async function handleGenerate() {
    if (!extracted) return;
    setGenerating(true);
    setError('');
    setFallbackNote('');
    const settings = loadSettings();

    try {
      const res = await authedFetch('/api/generate', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          content: extracted,
          aiMode: settings.aiMode,
          geminiApiKey: settings.geminiApiKey,
          geminiModelId: settings.geminiModelId,
          groqApiKey: settings.groqApiKey,
          groqModelId: settings.groqModelId,
          categoryOverride: category || undefined,
          userNotes: userNotes.trim() || undefined,
          language: settings.language,
        }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || 'AI generation failed.');
      setSchema(data.schema as NoteSchema);
      const used = String(data.usedProvider || 'ai');
      setUsedProvider(used);
      if (data.resolvedModel && (used === 'gemini' || used === 'groq')) {
        const key = used === 'gemini' ? 'geminiModelId' : 'groqModelId';
        if (settings[key] !== data.resolvedModel) {
          saveSettingsWithCloud({ ...settings, [key]: String(data.resolvedModel) });
        }
      }
      if (data.fallbackReason) setFallbackNote(String(data.fallbackReason));
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to generate note.');
    } finally {
      setGenerating(false);
    }
  }

  async function handleSave() {
    if (!extracted || !schema) return;
    setSaving(true);
    setError('');
    try {
      const id = crypto.randomUUID();
      const now = new Date().toISOString();
      const record: NoteRecord = {
        id,
        title: schema.title,
        category: schema.category,
        summary: schema.summary,
        content_json: schema,
        content_markdown: schemaToMarkdown(schema, extracted.canonicalUrl),
        source_url: extracted.canonicalUrl,
        source_platform: extracted.platform,
        extraction_status: extracted.status,
        ai_provider: usedProvider || 'offline',
        thumbnail_url: extracted.thumbnailUrl || '',
        is_favourite: false,
        tags: schema.tags || [],
        created_at: now,
        updated_at: now,
      };
      await upsertNote(record);
      router.replace(`/note/${id}`);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not save note.');
      setSaving(false);
    }
  }

  return (
    <div className={styles.page}>
      <div className={styles.topBar}>
        <Link href="/" className={styles.backBtn}>
          <ArrowLeft size={18} />
          <span>Back</span>
        </Link>
        <span className={styles.topTitle}>Preview</span>
        <span style={{ width: 60 }} />
      </div>

      {duplicate && (
        <div className={styles.warnBanner}>
          <AlertTriangle size={16} />
          <span>
            Already saved:{' '}
            <Link href={`/note/${duplicate.id}`} className={styles.inlineLink}>
              {duplicate.title}
            </Link>
          </span>
        </div>
      )}

      {extracting && (
        <div className={styles.stateCard}>
          <Loader2 size={22} className={styles.spinner} />
          <p className={styles.stateTitle}>Extracting content…</p>
          <p className={styles.stateUrl}>{url}</p>
        </div>
      )}

      {error && <div className={styles.errorBanner}>{error}</div>}

      {extracted && !extracting && (
        <>
          <div className={styles.card}>
            {extracted.thumbnailUrl && (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={extracted.thumbnailUrl} alt="" className={styles.thumb} />
            )}
            <div className={styles.cardBody}>
              <div className={styles.badgeRow}>
                <span className={styles.badge}>{extracted.platform}</span>
                <span className={styles.badgeMuted}>{extracted.status}</span>
              </div>
              <h1 className={styles.title}>{extracted.title}</h1>
              {extracted.author && <p className={styles.meta}>By {extracted.author}</p>}
              {extracted.description && (
                <p className={styles.description}>{extracted.description.slice(0, 320)}</p>
              )}
              {extracted.warnings.map((w, i) => (
                <p key={i} className={styles.warningText}>
                  {w}
                </p>
              ))}
            </div>
          </div>

          <div className={styles.card}>
            <div className={styles.cardBody}>
              <label htmlFor="cat-select" className={styles.fieldLabel}>
                Category (optional override)
              </label>
              <select
                id="cat-select"
                value={category}
                onChange={(e) => setCategory(e.target.value as NoteCategory | '')}
                className={styles.select}
              >
                <option value="">Auto-detect</option>
                {NOTE_CATEGORIES.map((c) => (
                  <option key={c} value={c}>
                    {c}
                  </option>
                ))}
              </select>

              <label htmlFor="user-notes" className={styles.fieldLabel}>
                Extra caption / notes (helpful for Instagram/Facebook)
              </label>
              <textarea
                id="user-notes"
                rows={3}
                placeholder="Paste post caption, ingredients, or personal thoughts…"
                value={userNotes}
                onChange={(e) => setUserNotes(e.target.value)}
                className={styles.textarea}
              />

              <button
                type="button"
                onClick={handleGenerate}
                disabled={generating}
                className={styles.primaryBtn}
              >
                {generating ? (
                  <>
                    <Loader2 size={16} className={styles.spinner} />
                    <span>Structuring note…</span>
                  </>
                ) : (
                  <>
                    <Sparkles size={16} />
                    <span>{schema ? 'Regenerate Note' : 'Generate Structured Note'}</span>
                  </>
                )}
              </button>
            </div>
          </div>
        </>
      )}

      {schema && (
        <div className={styles.card}>
          <div className={styles.cardBody}>
            <div className={styles.badgeRow}>
              <span className={styles.badge}>{schema.category}</span>
              <span className={styles.badgeMuted}>via {usedProvider}</span>
            </div>
            {fallbackNote && <p className={styles.warningText}>{fallbackNote}</p>}
            <h2 className={styles.draftTitle}>{schema.title}</h2>
            <p className={styles.description}>{schema.summary}</p>

            {schema.keyTakeaways.length > 0 && (
              <div className={styles.draftSection}>
                <h3>Key Takeaways</h3>
                <ul>
                  {schema.keyTakeaways.map((item, i) => (
                    <li key={i}>{item}</li>
                  ))}
                </ul>
              </div>
            )}

            {schema.sections.map((sec, i) => (
              <div key={i} className={styles.draftSection}>
                <h3>{sec.heading}</h3>
                <ul>
                  {sec.items.map((item, j) => (
                    <li key={j}>{item}</li>
                  ))}
                </ul>
              </div>
            ))}

            {schema.prompts && schema.prompts.length > 0 && (
              <div className={styles.draftSection}>
                <h3>Prompts &amp; Templates ({schema.prompts.length})</h3>
                {schema.prompts.map((p, i) => (
                  <div key={i} style={{ marginBottom: 10 }}>
                    <strong style={{ fontSize: '0.84rem' }}>{p.title || `Prompt ${i + 1}`}</strong>
                    <pre
                      style={{
                        margin: '4px 0 0',
                        padding: 10,
                        borderRadius: 8,
                        background: 'var(--surface-variant)',
                        border: '1px solid var(--hairline)',
                        whiteSpace: 'pre-wrap',
                        wordBreak: 'break-word',
                        fontSize: '0.78rem',
                      }}
                    >
                      {p.content}
                    </pre>
                  </div>
                ))}
              </div>
            )}

            {schema.resources && schema.resources.length > 0 && (
              <div className={styles.draftSection}>
                <h3>Tools, Repos &amp; Links ({schema.resources.length})</h3>
                <ul>
                  {schema.resources.map((r, i) => (
                    <li key={i}>
                      {r.url && /^https?:\/\//i.test(r.url) ? (
                        <a href={r.url} target="_blank" rel="noopener noreferrer" className={styles.inlineLink}>
                          {r.name}
                        </a>
                      ) : (
                        <strong>{r.name}</strong>
                      )}
                      {r.type ? ` (${r.type})` : ''}
                      {r.note ? ` — ${r.note}` : ''}
                    </li>
                  ))}
                </ul>
              </div>
            )}

            <button
              type="button"
              onClick={handleSave}
              disabled={saving}
              className={styles.saveBtn}
            >
              {saving ? (
                <Loader2 size={16} className={styles.spinner} />
              ) : (
                <Check size={16} />
              )}
              <span>{saving ? 'Saving…' : 'Save to Library'}</span>
            </button>
          </div>
        </div>
      )}
    </div>
  );
}

export default function PreviewPage() {
  return (
    <Suspense fallback={<div style={{ padding: 24, color: 'var(--text-secondary)' }}>Loading preview…</div>}>
      <PreviewInner />
    </Suspense>
  );
}
