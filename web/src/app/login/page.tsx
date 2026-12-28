'use client';

import { Suspense, useEffect, useState } from 'react';
import { useRouter, useSearchParams } from 'next/navigation';
import { KeyRound, Loader2, Lock, ShieldCheck } from 'lucide-react';
import { getSupabaseClient, isSupabaseConfigured } from '@/lib/supabase';
import styles from './login.module.css';

function LoginInner() {
  const router = useRouter();
  const params = useSearchParams();
  const initialMfa = params.get('mfa') === '1';

  const [mode, setMode] = useState<'signin' | 'signup'>('signin');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [mfaStep, setMfaStep] = useState(initialMfa);
  const [mfaFactorId, setMfaFactorId] = useState('');
  const [totpCode, setTotpCode] = useState('');
  const [loading, setLoading] = useState(false);
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');

  useEffect(() => {
    if (!isSupabaseConfigured()) return;
    const client = getSupabaseClient();
    if (!client) return;

    client.auth.getSession().then(async ({ data }) => {
      if (!data.session) return;
      const { data: aal } = await client.auth.mfa.getAuthenticatorAssuranceLevel();
      if (aal?.nextLevel === 'aal2' && aal.currentLevel !== 'aal2') {
        const { data: factors } = await client.auth.mfa.listFactors();
        const verified = factors?.totp?.find((f) => f.status === 'verified');
        if (verified) {
          setMfaFactorId(verified.id);
          setMfaStep(true);
        }
      } else {
        router.replace('/');
      }
    });
  }, [router]);

  async function handleAuthSubmit(e: React.FormEvent) {
    e.preventDefault();
    const client = getSupabaseClient();
    if (!client) {
      setError('Supabase is not configured yet.');
      return;
    }

    setLoading(true);
    setError('');
    setMessage('');

    try {
      if (mode === 'signup') {
        const { error: signUpErr } = await client.auth.signUp({ email, password });
        if (signUpErr) throw signUpErr;
        setMessage('Account created! Check your email to confirm, then sign in.');
        setMode('signin');
      } else {
        const { error: signInErr } = await client.auth.signInWithPassword({ email, password });
        if (signInErr) throw signInErr;

        const { data: aal } = await client.auth.mfa.getAuthenticatorAssuranceLevel();
        if (aal?.nextLevel === 'aal2' && aal.currentLevel !== 'aal2') {
          const { data: factors } = await client.auth.mfa.listFactors();
          const verified = factors?.totp?.find((f) => f.status === 'verified');
          if (verified) {
            setMfaFactorId(verified.id);
            setMfaStep(true);
            return;
          }
        }
        router.replace('/');
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Authentication failed.');
    } finally {
      setLoading(false);
    }
  }

  async function handleVerifyTotp(e: React.FormEvent) {
    e.preventDefault();
    const client = getSupabaseClient();
    if (!client || !mfaFactorId) return;

    setLoading(true);
    setError('');
    try {
      const { data: challenge, error: chErr } = await client.auth.mfa.challenge({
        factorId: mfaFactorId,
      });
      if (chErr) throw chErr;

      const { error: vErr } = await client.auth.mfa.verify({
        factorId: mfaFactorId,
        challengeId: challenge.id,
        code: totpCode.trim(),
      });
      if (vErr) throw vErr;

      router.replace('/');
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Invalid authenticator code.');
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className={styles.wrap}>
      <div className={styles.card}>
        <div className={styles.iconCircle}>
          {mfaStep ? <KeyRound size={24} /> : <Lock size={24} />}
        </div>
        <h1 className={styles.title}>{mfaStep ? '2-Step Verification' : 'Pinchly'}</h1>
        <p className={styles.subtitle}>
          {mfaStep
            ? 'Enter the 6-digit code from Microsoft Authenticator or your authenticator app.'
            : 'Private, encrypted cloud access to your notes.'}
        </p>

        {error && <div className={styles.error}>{error}</div>}
        {message && <div className={styles.success}>{message}</div>}

        {mfaStep ? (
          <form onSubmit={handleVerifyTotp} className={styles.form}>
            <input
              type="text"
              inputMode="numeric"
              autoComplete="one-time-code"
              maxLength={6}
              placeholder="000000"
              value={totpCode}
              onChange={(e) => setTotpCode(e.target.value.replace(/\D/g, '').slice(0, 6))}
              className={styles.codeInput}
              required
            />
            <button type="submit" disabled={loading || totpCode.length !== 6} className={styles.primaryBtn}>
              {loading ? <Loader2 size={16} className={styles.spinner} /> : <ShieldCheck size={16} />}
              <span>Verify &amp; Unlock</span>
            </button>
          </form>
        ) : (
          <>
            <form onSubmit={handleAuthSubmit} className={styles.form}>
              <input
                type="email"
                autoComplete="email"
                placeholder="Email address"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                className={styles.input}
                required
              />
              <input
                type="password"
                autoComplete={mode === 'signup' ? 'new-password' : 'current-password'}
                placeholder="Password (min 6 chars)"
                minLength={6}
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                className={styles.input}
                required
              />
              <button type="submit" disabled={loading} className={styles.primaryBtn}>
                {loading && <Loader2 size={16} className={styles.spinner} />}
                <span>{mode === 'signup' ? 'Create Account' : 'Sign In'}</span>
              </button>
            </form>

            <button
              type="button"
              onClick={() => {
                setMode((m) => (m === 'signin' ? 'signup' : 'signin'));
                setError('');
                setMessage('');
              }}
              className={styles.switchBtn}
            >
              {mode === 'signin'
                ? "Don't have an account? Create one"
                : 'Already have an account? Sign in'}
            </button>
          </>
        )}
      </div>
    </div>
  );
}

export default function LoginPage() {
  return (
    <Suspense fallback={<div style={{ padding: 24, textAlign: 'center' }}>Loading…</div>}>
      <LoginInner />
    </Suspense>
  );
}
