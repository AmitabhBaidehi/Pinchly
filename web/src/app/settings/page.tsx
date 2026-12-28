'use client';

import { useEffect, useState } from 'react';
import { Check, Eye, EyeOff, Loader2, RefreshCw, Smartphone } from 'lucide-react';
import { SecurityCard } from '@/components/SecurityCard';
import { authedFetch } from '@/lib/auth-fetch';
import { DEFAULT_SETTINGS, loadSettings, saveSettings } from '@/lib/settings';
import { isSupabaseConfigured } from '@/lib/supabase';
import type { AiProviderMode, PinchlySettings } from '@/lib/types';
import styles from './settings.module.css';

export default function SettingsPage() {
  const [settings, setSettings] = useState<PinchlySettings>(DEFAULT_SETTINGS);
  const [showGemini, setShowGemini] = useState(false);
  const [showGroq, setShowGroq] = useState(false);
  const [showNotion, setShowNotion] = useState(false);
  const [showMeta, setShowMeta] = useState(false);
  const [saved, setSaved] = useState(false);
  const [origin, setOrigin] = useState('https://your-pinchly-url.vercel.app');

  const [geminiModels, setGeminiModels] = useState<string[]>([]);
  const [geminiTesting, setGeminiTesting] = useState(false);
  const [geminiStatus, setGeminiStatus] = useState<{ ok: boolean; text: string } | null>(null);

  const [groqModels, setGroqModels] = useState<string[]>([]);
  const [groqTesting, setGroqTesting] = useState(false);
  const [groqStatus, setGroqStatus] = useState<{ ok: boolean; text: string } | null>(null);

  useEffect(() => {
    setSettings(loadSettings());
    if (typeof window !== 'undefined') setOrigin(window.location.origin);
  }, []);

  async function testAndFetchModels(provider: 'gemini' | 'groq') {
    const apiKey = provider === 'gemini' ? settings.geminiApiKey.trim() : settings.groqApiKey.trim();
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
        saveSettings(nextSettings);
      }
      setStatus({
        ok: true,
        text: `Connected! ${list.length} models found · selected ${nextModel}`,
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

  function update<K extends keyof PinchlySettings>(key: K, value: PinchlySettings[K]) {
    setSettings((prev) => ({ ...prev, [key]: value }));
    setSaved(false);
  }

  function handleSave(e: React.FormEvent) {
    e.preventDefault();
    saveSettings(settings);
    setSaved(true);
    setTimeout(() => setSaved(false), 2500);
  }

  const supabaseReady = isSupabaseConfigured();

  return (
    <form className={styles.page} onSubmit={handleSave}>
      <header>
        <h1 className="pageTitle">Settings</h1>
        <p className="pageSubtitle">Keys stay only in this browser (BYOK).</p>
      </header>

      <SecurityCard />

      <section className={styles.group}>
        <h2 className="sectionLabel">Database Sync</h2>
        <div className={styles.card}>
          <div className={styles.rowBetween}>
            <span className={styles.rowTitle}>Supabase Cloud Sync</span>
            <span className={supabaseReady ? styles.okBadge : styles.mutedBadge}>
              {supabaseReady ? 'Connected' : 'Local Fallback'}
            </span>
          </div>
          <p className={styles.helper}>
            {supabaseReady
              ? 'Notes sync across your iPhone and PC through Supabase.'
              : 'Add NEXT_PUBLIC_SUPABASE_URL and NEXT_PUBLIC_SUPABASE_ANON_KEY to web/.env.local to turn on cloud sync.'}
          </p>
        </div>
      </section>

      <section className={styles.group}>
        <h2 className="sectionLabel">AI Provider Routing</h2>
        <div className={styles.card}>
          <label htmlFor="ai-mode" className={styles.label}>
            Mode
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

      <section className={styles.group}>
        <h2 className="sectionLabel">BYOK API Keys</h2>
        <div className={styles.card}>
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
              {showGemini ? <EyeOff size={17} /> : <Eye size={17} />}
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
              {showGroq ? <EyeOff size={17} /> : <Eye size={17} />}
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
        </div>
      </section>

      <section className={styles.group}>
        <h2 className="sectionLabel">Notion Export (Optional)</h2>
        <div className={styles.card}>
          <label htmlFor="notion-token" className={styles.label}>
            Integration Token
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
              {showNotion ? <EyeOff size={17} /> : <Eye size={17} />}
            </button>
          </div>

          <label htmlFor="notion-db" className={styles.label}>
            Database ID
          </label>
          <input
            id="notion-db"
            type="text"
            value={settings.notionDatabaseId}
            onChange={(e) => update('notionDatabaseId', e.target.value)}
            placeholder="32-character database ID"
            className={styles.input}
          />
        </div>
      </section>

      <section className={styles.group}>
        <h2 className="sectionLabel">Meta oEmbed API (Instagram &amp; Facebook)</h2>
        <div className={styles.card}>
          <label htmlFor="meta-token" className={styles.label}>
            Meta App Access Token (App_ID|Client_Token)
          </label>
          <div className={styles.secretRow}>
            <input
              id="meta-token"
              type={showMeta ? 'text' : 'password'}
              value={settings.metaAccessToken}
              onChange={(e) => update('metaAccessToken', e.target.value)}
              placeholder="123456789|abcdef..."
              className={styles.input}
            />
            <button
              type="button"
              onClick={() => setShowMeta((v) => !v)}
              className={styles.eyeBtn}
              aria-label="Toggle Meta token visibility"
            >
              {showMeta ? <EyeOff size={17} /> : <Eye size={17} />}
            </button>
          </div>
          <p className={styles.helper}>
            Create a Meta App at developers.facebook.com → add <strong>oEmbed Read</strong> product → paste <code>APP_ID|CLIENT_TOKEN</code> here.
          </p>
        </div>
      </section>

      <button type="submit" className={styles.saveBtn}>
        {saved ? (
          <>
            <Check size={17} />
            <span>Saved!</span>
          </>
        ) : (
          <span>Save Settings</span>
        )}
      </button>

      <section className={styles.group}>
        <h2 className="sectionLabel">iPhone Share Sheet Setup</h2>
        <div className={styles.card}>
          <div className={styles.shortcutHeader}>
            <Smartphone size={18} className={styles.shortcutIcon} />
            <span className={styles.rowTitle}>Add “Share to Pinchly” Shortcut</span>
          </div>
          <ol className={styles.steps}>
            <li>Open the <strong>Shortcuts</strong> app on iPhone → tap <strong>+</strong>.</li>
            <li>Tap shortcut info (<strong>i</strong>) → enable <strong>Show in Share Sheet</strong> (URLs &amp; Text).</li>
            <li>Add action <strong>URL</strong>: <code>{origin}/preview?url=</code> followed by <strong>Shortcut Input</strong>.</li>
            <li>Add action <strong>Open URLs</strong>. Done — share any Reel, YouTube video, or link straight into Pinchly!</li>
          </ol>
        </div>
      </section>
    </form>
  );
}
