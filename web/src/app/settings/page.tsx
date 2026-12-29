'use client';

import { useEffect, useState } from 'react';
import {
  Check,
  ChevronDown,
  Eye,
  EyeOff,
  Loader2,
  Moon,
  RefreshCw,
  Sliders,
  Smartphone,
  Sun,
} from 'lucide-react';
import { SecurityCard } from '@/components/SecurityCard';
import { useTheme } from '@/components/ThemeProvider';
import { authedFetch } from '@/lib/auth-fetch';
import {
  DEFAULT_SETTINGS,
  loadSettings,
  saveSettingsWithCloud,
  syncSettingsFromCloud,
} from '@/lib/settings';
import { isSupabaseConfigured } from '@/lib/supabase';
import type { AiProviderMode, PinchlySettings } from '@/lib/types';
import styles from './settings.module.css';

export default function SettingsPage() {
  const { theme, setTheme } = useTheme();
  const [settings, setSettings] = useState<PinchlySettings>(DEFAULT_SETTINGS);
  const [advancedOpen, setAdvancedOpen] = useState(false);
  const [showGemini, setShowGemini] = useState(false);
  const [showGroq, setShowGroq] = useState(false);
  const [showNotion, setShowNotion] = useState(false);
  const [showMeta, setShowMeta] = useState(false);
  const [saved, setSaved] = useState(false);
  const [saveNotice, setSaveNotice] = useState('');
  const [copiedShortcut, setCopiedShortcut] = useState(false);
  const shortcutBaseUrl = 'https://pinchly.vercel.app/preview?url=';

  const [geminiModels, setGeminiModels] = useState<string[]>([]);
  const [geminiTesting, setGeminiTesting] = useState(false);
  const [geminiStatus, setGeminiStatus] = useState<{ ok: boolean; text: string } | null>(null);

  const [groqModels, setGroqModels] = useState<string[]>([]);
  const [groqTesting, setGroqTesting] = useState(false);
  const [groqStatus, setGroqStatus] = useState<{ ok: boolean; text: string } | null>(null);

  useEffect(() => {
    setSettings(loadSettings());
    syncSettingsFromCloud().then(setSettings);
  }, []);

  async function copyShortcutUrl() {
    try {
      await navigator.clipboard.writeText(shortcutBaseUrl);
      setCopiedShortcut(true);
      setTimeout(() => setCopiedShortcut(false), 2000);
    } catch {
      // ignore
    }
  }

  function update<K extends keyof PinchlySettings>(key: K, value: PinchlySettings[K]) {
    setSettings((prev) => ({ ...prev, [key]: value }));
    setSaved(false);
  }

  async function handleSave(e: React.FormEvent) {
    e.preventDefault();
    const res = await saveSettingsWithCloud(settings);
    setSaved(true);
    setSaveNotice(
      res.synced
        ? 'Synced across all devices!'
        : res.error
        ? `Saved locally (run schema_v3_user_settings.sql for cloud sync)`
        : 'Saved locally.'
    );
    setTimeout(() => setSaved(false), 3200);
  }

  async function testAndFetchModels(provider: 'gemini' | 'groq') {
    const apiKey =
      provider === 'gemini' ? settings.geminiApiKey.trim() : settings.groqApiKey.trim();
    const setTesting = provider === 'gemini' ? setGeminiTesting : setGroqTesting;
    const setStatus = provider === 'gemini' ? setGeminiStatus : setGroqStatus;
    const setModels = provider === 'gemini' ? setGeminiModels : setGroqModels;
    const modelField = provider === 'gemini' ? 'geminiModelId' : 'groqModelId';

    if (!apiKey) {
      setStatus({ ok: false, text: 'Paste an API key first.' });
      return;
    }

    setTesting(true);
    setStatus(null);
    try {
      const res = await authedFetch('/api/models', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ provider, apiKey }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || 'Connection test failed.');

      const list = Array.isArray(data.models) ? (data.models as string[]) : [];
      setModels(list);
      const recommended = String(data.recommended || list[0] || '');
      const current = settings[modelField];
      const nextModel = list.includes(current) ? current : recommended;

      if (nextModel) {
        const nextSettings = { ...settings, [modelField]: nextModel };
        setSettings(nextSettings);
        await saveSettingsWithCloud(nextSettings);
      }
      setStatus({
        ok: true,
        text: `Connected · ${list.length} models found · selected ${nextModel}`,
      });
    } catch (err) {
      setStatus({
        ok: false,
        text: err instanceof Error ? err.message : 'Failed to connect.',
      });
    } finally {
      setTesting(false);
    }
  }

  const supabaseReady = isSupabaseConfigured();

  return (
    <form className={styles.page} onSubmit={handleSave}>
      <header>
        <h1 className="pageTitle">Settings</h1>
        <p className="pageSubtitle">Account, appearance, sync, and integrations.</p>
      </header>

      <SecurityCard />

      <section className={styles.group}>
        <h2 className="sectionLabel">Appearance</h2>
        <div className={styles.card}>
          <div className={styles.rowBetween}>
            <span className={styles.rowTitle}>Theme</span>
            <div className={styles.themeSwitch} role="group" aria-label="Theme mode">
              <button
                type="button"
                onClick={() => setTheme('dark')}
                className={`${styles.themeOption} ${theme === 'dark' ? styles.themeActive : ''}`}
              >
                <Moon size={14} />
                <span>Hyper Dark</span>
              </button>
              <button
                type="button"
                onClick={() => setTheme('light')}
                className={`${styles.themeOption} ${theme === 'light' ? styles.themeActive : ''}`}
              >
                <Sun size={14} />
                <span>Soft Light</span>
              </button>
            </div>
          </div>
        </div>
      </section>

      <section className={styles.group}>
        <h2 className="sectionLabel">Sync &amp; Language</h2>
        <div className={styles.card}>
          <div className={styles.rowBetween}>
            <span className={styles.rowTitle}>Supabase Cloud Sync</span>
            <span className={supabaseReady ? styles.okBadge : styles.mutedBadge}>
              {supabaseReady ? 'Connected' : 'Local Fallback'}
            </span>
          </div>
          <p className={styles.helper}>
            {supabaseReady
              ? 'Notes sync across desktop and mobile through Supabase with per-user RLS.'
              : 'Add Supabase environment variables to enable cloud sync.'}
          </p>

          <div className={styles.divider} />

          <label htmlFor="language" className={styles.label}>
            Output Language
          </label>
          <select
            id="language"
            value={settings.language}
            onChange={(e) => update('language', e.target.value)}
            className={styles.input}
          >
            <option value="English">English</option>
            <option value="Hinglish">Hinglish</option>
            <option value="Hindi">Hindi</option>
          </select>
        </div>
      </section>

      {/* Collapsible Advanced / AI Routing Accordion */}
      <section className={styles.group}>
        <button
          type="button"
          className={styles.accordionTrigger}
          onClick={() => setAdvancedOpen((v) => !v)}
          aria-expanded={advancedOpen}
        >
          <div className={styles.accordionLeft}>
            <span className={styles.accordionIcon}>
              <Sliders size={16} />
            </span>
            <div>
              <div className={styles.rowTitle}>Advanced / AI Routing</div>
              <div className={styles.accordionSub}>
                BYOK API keys, model selection, Notion &amp; Meta oEmbed
              </div>
            </div>
          </div>
          <ChevronDown
            size={18}
            className={`${styles.chevron} ${advancedOpen ? styles.chevronOpen : ''}`}
          />
        </button>

        {advancedOpen && (
          <div className={styles.accordionPanel}>
            <div className={styles.card}>
              <label htmlFor="ai-mode" className={styles.label}>
                Routing Mode
              </label>
              <select
                id="ai-mode"
                value={settings.aiMode}
                onChange={(e) => update('aiMode', e.target.value as AiProviderMode)}
                className={styles.input}
              >
                <option value="smartAuto">Smart Auto (Groq ≤ 10k, Gemini &gt; 10k + fallback)</option>
                <option value="gemini">Gemini Only</option>
                <option value="groq">Groq Only</option>
                <option value="offline">Offline Extractor Only</option>
              </select>

              <div className={styles.divider} />

              <label htmlFor="gemini-key" className={styles.label}>
                Gemini API Key
              </label>
              <div className={styles.secretRow}>
                <input
                  id="gemini-key"
                  type={showGemini ? 'text' : 'password'}
                  value={settings.geminiApiKey}
                  onChange={(e) => update('geminiApiKey', e.target.value)}
                  placeholder="AIza..."
                  className={styles.input}
                />
                <button
                  type="button"
                  onClick={() => setShowGemini((v) => !v)}
                  className={styles.eyeBtn}
                  aria-label="Toggle Gemini key visibility"
                >
                  {showGemini ? <EyeOff size={16} /> : <Eye size={16} />}
                </button>
              </div>
              {geminiModels.length > 0 ? (
                <select
                  value={settings.geminiModelId}
                  onChange={(e) => update('geminiModelId', e.target.value)}
                  className={styles.input}
                  aria-label="Gemini Model"
                >
                  {geminiModels.map((m) => (
                    <option key={m} value={m}>
                      {m}
                    </option>
                  ))}
                </select>
              ) : (
                <input
                  type="text"
                  value={settings.geminiModelId}
                  onChange={(e) => update('geminiModelId', e.target.value)}
                  placeholder="Auto-select latest available model"
                  className={styles.input}
                  aria-label="Gemini Model ID"
                />
              )}
              <div className={styles.testRow}>
                <button
                  type="button"
                  onClick={() => testAndFetchModels('gemini')}
                  disabled={geminiTesting}
                  className={styles.testBtn}
                >
                  {geminiTesting ? <Loader2 size={14} className={styles.spinner} /> : <RefreshCw size={14} />}
                  <span>{geminiTesting ? 'Testing…' : 'Test & Fetch Models'}</span>
                </button>
              </div>
              {geminiStatus && (
                <p className={geminiStatus.ok ? styles.statusOk : styles.statusErr}>
                  {geminiStatus.text}
                </p>
              )}

              <div className={styles.divider} />

              <label htmlFor="groq-key" className={styles.label}>
                Groq API Key
              </label>
              <div className={styles.secretRow}>
                <input
                  id="groq-key"
                  type={showGroq ? 'text' : 'password'}
                  value={settings.groqApiKey}
                  onChange={(e) => update('groqApiKey', e.target.value)}
                  placeholder="gsk_..."
                  className={styles.input}
                />
                <button
                  type="button"
                  onClick={() => setShowGroq((v) => !v)}
                  className={styles.eyeBtn}
                  aria-label="Toggle Groq key visibility"
                >
                  {showGroq ? <EyeOff size={16} /> : <Eye size={16} />}
                </button>
              </div>
              {groqModels.length > 0 ? (
                <select
                  value={settings.groqModelId}
                  onChange={(e) => update('groqModelId', e.target.value)}
                  className={styles.input}
                  aria-label="Groq Model"
                >
                  {groqModels.map((m) => (
                    <option key={m} value={m}>
                      {m}
                    </option>
                  ))}
                </select>
              ) : (
                <input
                  type="text"
                  value={settings.groqModelId}
                  onChange={(e) => update('groqModelId', e.target.value)}
                  placeholder="Auto-select latest available model"
                  className={styles.input}
                  aria-label="Groq Model ID"
                />
              )}
              <div className={styles.testRow}>
                <button
                  type="button"
                  onClick={() => testAndFetchModels('groq')}
                  disabled={groqTesting}
                  className={styles.testBtn}
                >
                  {groqTesting ? <Loader2 size={14} className={styles.spinner} /> : <RefreshCw size={14} />}
                  <span>{groqTesting ? 'Testing…' : 'Test & Fetch Models'}</span>
                </button>
              </div>
              {groqStatus && (
                <p className={groqStatus.ok ? styles.statusOk : styles.statusErr}>
                  {groqStatus.text}
                </p>
              )}

              <div className={styles.divider} />

              <label htmlFor="notion-token" className={styles.label}>
                Notion Integration Token
              </label>
              <div className={styles.secretRow}>
                <input
                  id="notion-token"
                  type={showNotion ? 'text' : 'password'}
                  value={settings.notionToken}
                  onChange={(e) => update('notionToken', e.target.value)}
                  placeholder="ntn_..."
                  className={styles.input}
                />
                <button
                  type="button"
                  onClick={() => setShowNotion((v) => !v)}
                  className={styles.eyeBtn}
                  aria-label="Toggle Notion token visibility"
                >
                  {showNotion ? <EyeOff size={16} /> : <Eye size={16} />}
                </button>
              </div>
              <input
                id="notion-db"
                type="text"
                value={settings.notionDatabaseId}
                onChange={(e) => update('notionDatabaseId', e.target.value)}
                placeholder="Notion Database ID or full database URL"
                className={styles.input}
              />

              <div className={styles.divider} />

              <label htmlFor="meta-token" className={styles.label}>
                Meta oEmbed Access Token (Instagram &amp; Facebook)
              </label>
              <div className={styles.secretRow}>
                <input
                  id="meta-token"
                  type={showMeta ? 'text' : 'password'}
                  value={settings.metaAccessToken}
                  onChange={(e) => update('metaAccessToken', e.target.value)}
                  placeholder="APP_ID|CLIENT_TOKEN"
                  className={styles.input}
                />
                <button
                  type="button"
                  onClick={() => setShowMeta((v) => !v)}
                  className={styles.eyeBtn}
                  aria-label="Toggle Meta token visibility"
                >
                  {showMeta ? <EyeOff size={16} /> : <Eye size={16} />}
                </button>
              </div>
            </div>
          </div>
        )}
      </section>

      <button type="submit" className={styles.saveBtn}>
        {saved ? (
          <>
            <Check size={17} />
            <span>{saveNotice || 'Settings Saved'}</span>
          </>
        ) : (
          <span>Save Settings</span>
        )}
      </button>

      <section className={styles.group}>
        <h2 className="sectionLabel">iPhone Share Sheet (iOS 17+)</h2>
        <div className={styles.card}>
          <div className={styles.rowBetween}>
            <div className={styles.shortcutHeader}>
              <Smartphone size={17} className={styles.shortcutIcon} />
              <span className={styles.rowTitle}>Add “Share to Pinchly” Shortcut</span>
            </div>
            <button
              type="button"
              onClick={copyShortcutUrl}
              className={styles.testBtn}
            >
              {copiedShortcut ? <Check size={13} /> : null}
              <span>{copiedShortcut ? 'Copied!' : 'Copy URL'}</span>
            </button>
          </div>
          <ol className={styles.steps}>
            <li>Open <strong>Shortcuts</strong> on iPhone → tap <strong>+</strong> (top right).</li>
            <li>Tap the <strong>name</strong> at the top → <strong>Rename</strong> to <strong>Share to Pinchly</strong>.</li>
            <li>Tap the <strong>ⓘ</strong> (info icon) at bottom → turn ON <strong>Show in Share Sheet</strong> → tap <strong>Done</strong>.</li>
            <li>Tap the top line (<em>“Receive Any input…”</em>) → keep only <strong>URLs</strong> and <strong>Text</strong>.</li>
            <li>Add action <strong>URL Encode</strong> → set input to <strong>Shortcut Input</strong> (keeps <code>?</code> and <code>&amp;</code> safe).</li>
            <li>Add action <strong>URL</strong> → paste <code>{shortcutBaseUrl}</code> and immediately after it insert <strong>URL Encoded Text</strong>.</li>
            <li>Add action <strong>Open URLs</strong> → tap <strong>Done</strong>!</li>
          </ol>
          <p className={styles.helper}>
            Now on any YouTube video, Instagram Reel, or Safari page, tap <strong>Share → Share to Pinchly</strong> to open it straight in Pinchly.
          </p>
        </div>
      </section>
    </form>
  );
}
