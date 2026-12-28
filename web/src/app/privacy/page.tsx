import type { Metadata } from 'next';
import Link from 'next/link';

export const metadata: Metadata = {
  title: 'Privacy Policy — Pinchly',
  description: 'Privacy Policy for Pinchly Web & Mobile App.',
};

export default function PrivacyPage() {
  return (
    <div style={{ maxWidth: 680, margin: '0 auto', display: 'flex', flexDirection: 'column', gap: 16 }}>
      <header>
        <h1 className="pageTitle">Privacy Policy</h1>
        <p className="pageSubtitle">Last updated: December 2026</p>
      </header>

      <div
        style={{
          background: 'var(--surface)',
          border: '1px solid var(--hairline)',
          borderRadius: 'var(--radius-lg)',
          padding: 20,
          lineHeight: 1.6,
          fontSize: '0.94rem',
          color: 'var(--text-secondary)',
          display: 'flex',
          flexDirection: 'column',
          gap: 12,
        }}
      >
        <p style={{ margin: 0 }}>
          <strong style={{ color: 'var(--text-primary)' }}>Pinchly</strong> is a personal knowledge
          clipper that lets users save and structure URLs, articles, and video metadata into their
          own private note library.
        </p>

        <h2 style={{ margin: '8px 0 0', fontSize: '1rem', color: 'var(--text-primary)' }}>
          Data Storage &amp; Authentication
        </h2>
        <p style={{ margin: 0 }}>
          Saved notes are stored securely in your authenticated Supabase account protected by Row
          Level Security (RLS) so only you can access your data. We do not sell, rent, or share
          your personal information with third parties.
        </p>

        <h2 style={{ margin: '8px 0 0', fontSize: '1rem', color: 'var(--text-primary)' }}>
          Bring Your Own API Keys (BYOK)
        </h2>
        <p style={{ margin: 0 }}>
          Third-party API keys you configure (Gemini, Groq, Notion, or Meta oEmbed) are stored
          locally in your browser and are only sent to the respective service when you trigger an
          extraction, note generation, or export action.
        </p>

        <h2 style={{ margin: '8px 0 0', fontSize: '1rem', color: 'var(--text-primary)' }}>
          Data Deletion
        </h2>
        <p style={{ margin: 0 }}>
          You can delete individual notes anytime directly inside Pinchly, or remove your entire
          account data by deleting your user record from Supabase.
        </p>

        <h2 style={{ margin: '8px 0 0', fontSize: '1rem', color: 'var(--text-primary)' }}>
          Contact
        </h2>
        <p style={{ margin: 0 }}>
          For questions about this policy, please open an issue at{' '}
          <a
            href="https://github.com/AmitabhBaidehi/Pinchly"
            target="_blank"
            rel="noopener noreferrer"
            style={{ color: 'var(--primary)', fontWeight: 600 }}
          >
            github.com/AmitabhBaidehi/Pinchly
          </a>
          .
        </p>
      </div>

      <Link href="/" style={{ color: 'var(--primary)', fontWeight: 600, fontSize: '0.92rem' }}>
        ← Back to Pinchly
      </Link>
    </div>
  );
}
