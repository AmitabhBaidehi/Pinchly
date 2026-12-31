'use client';

import { Suspense, useCallback, useEffect, useMemo, useState } from 'react';
import Link from 'next/link';
import { useRouter, useSearchParams } from 'next/navigation';
import {
  ArrowLeft,
  CheckCircle2,
  Eye,
  EyeOff,
  KeyRound,
  Loader2,
  Moon,
  ShieldCheck,
  Sun,
} from 'lucide-react';
import { useTheme } from '@/components/ThemeProvider';
import { TurnstileWidget } from '@/components/TurnstileWidget';
import { getSupabaseClient, isGoogleOAuthSession, isSupabaseConfigured } from '@/lib/supabase';
import styles from './login.module.css';

type AuthMode = 'signin' | 'signup' | 'forgot';

const MAX_FAILED_ATTEMPTS = 5;
const COOLDOWN_SECONDS = 30;
const TURNSTILE_ENABLED = Boolean(process.env.NEXT_PUBLIC_TURNSTILE_SITE_KEY);

function getPasswordStrength(pw: string): { score: number; label: string; hint: string } {
  if (!pw) return { score: 0, label: '', hint: 'Use at least 8 characters.' };
  let score = 0;
  if (pw.length >= 8) score++;
  if (/[A-Z]/.test(pw) && /[a-z]/.test(pw)) score++;
  if (/\d/.test(pw)) score++;
  if (/[^A-Za-z0-9]/.test(pw)) score++;

  if (pw.length < 8) return { score: 1, label: 'Too short', hint: 'Minimum 8 characters required.' };
  if (score <= 2) return { score: 2, label: 'Fair', hint: 'Add uppercase letters, numbers, or symbols.' };
  if (score === 3) return { score: 3, label: 'Good', hint: 'Add a symbol for extra strength.' };
  return { score: 4, label: 'Strong', hint: 'Great password.' };
}

function LoginInner() {
  const router = useRouter();
  const params = useSearchParams();
  const { theme, toggleTheme } = useTheme();
  const initialMfa = params.get('mfa') === '1';

  const [mode, setMode] = useState<AuthMode>('signin');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);

  const [emailErr, setEmailErr] = useState('');
  const [passwordErr, setPasswordErr] = useState('');

  const [mfaStep, setMfaStep] = useState(initialMfa);
  const [mfaFactorId, setMfaFactorId] = useState('');
  const [totpCode, setTotpCode] = useState('');

  const [captchaToken, setCaptchaToken] = useState('');
  const [captchaReset, setCaptchaReset] = useState(0);

  const [failedAttempts, setFailedAttempts] = useState(0);
  const [cooldown, setCooldown] = useState(0);

  const [loading, setLoading] = useState(false);
  const [oauthLoading, setOauthLoading] = useState(false);
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');

  const strength = useMemo(() => getPasswordStrength(password), [password]);

  const handleVerifyCaptcha = useCallback((token: string) => setCaptchaToken(token), []);
  const handleExpireCaptcha = useCallback(() => setCaptchaToken(''), []);

  useEffect(() => {
    if (cooldown <= 0) return;
    const id = setInterval(() => {
      setCooldown((prev) => (prev <= 1 ? 0 : prev - 1));
    }, 1000);
    return () => clearInterval(id);
  }, [cooldown]);

  useEffect(() => {
    if (!isSupabaseConfigured()) return;
    const client = getSupabaseClient();
    if (!client) return;

    client.auth.getSession().then(async ({ data }) => {
      if (!data.session) return;
      if (isGoogleOAuthSession(data.session)) {
        router.replace('/');
        return;
      }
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

  function validateInputs(): boolean {
    let ok = true;
    setEmailErr('');
    setPasswordErr('');

    const cleanEmail = email.trim();
    if (!cleanEmail || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(cleanEmail)) {
      setEmailErr('Enter a valid email address.');
      ok = false;
    }

    if (mode !== 'forgot') {
      if (!password) {
        setPasswordErr('Enter your password.');
        ok = false;
      } else if (mode === 'signup' && password.length < 8) {
        setPasswordErr('Password must be at least 8 characters.');
        ok = false;
      }
    }
    return ok;
  }

  function switchMode(next: AuthMode) {
    setMode(next);
    setError('');
    setMessage('');
    setEmailErr('');
    setPasswordErr('');
    setCaptchaToken('');
    setCaptchaReset((v) => v + 1);
  }

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (cooldown > 0) return;
    if (!validateInputs()) return;

    if (TURNSTILE_ENABLED && !captchaToken) {
      setError('Please complete the security check below.');
      return;
    }

    const client = getSupabaseClient();
    if (!client) {
      setError('Authentication service is not configured.');
      return;
    }

    setLoading(true);
    setError('');
    setMessage('');

    const captchaOption = captchaToken ? { captchaToken } : undefined;

    try {
      if (mode === 'forgot') {
        const redirectTo =
          typeof window !== 'undefined' ? `${window.location.origin}/login` : undefined;
        const { error: resetErr } = await client.auth.resetPasswordForEmail(email.trim(), {
          redirectTo,
          ...(captchaOption ? { captchaToken: captchaOption.captchaToken } : {}),
        });
        if (resetErr) {
          if (resetErr.status === 429) {
            setCooldown(COOLDOWN_SECONDS);
            throw new Error(`Too many requests. Try again in ${COOLDOWN_SECONDS}s.`);
          }
          // Generic success message prevents email enumeration
        }
        setMessage('If an account exists for that email, a password reset link has been sent.');
        setCaptchaToken('');
        setCaptchaReset((v) => v + 1);
        return;
      }

      if (mode === 'signup') {
        const { error: signUpErr } = await client.auth.signUp({
          email: email.trim(),
          password,
          ...(captchaOption ? { options: { captchaToken: captchaOption.captchaToken } } : {}),
        });
        if (signUpErr) {
          if (signUpErr.status === 429) {
            setCooldown(COOLDOWN_SECONDS);
            throw new Error(`Too many attempts. Please wait ${COOLDOWN_SECONDS}s.`);
          }
          throw new Error(signUpErr.message || 'Could not create account.');
        }
        setMessage('Check your email to confirm your account, then sign in.');
        setMode('signin');
        setCaptchaToken('');
        setCaptchaReset((v) => v + 1);
        return;
      }

      // Sign In
      const { error: signInErr } = await client.auth.signInWithPassword({
        email: email.trim(),
        password,
        ...(captchaOption ? { options: { captchaToken: captchaOption.captchaToken } } : {}),
      });

      if (signInErr) {
        const nextAttempts = failedAttempts + 1;
        setFailedAttempts(nextAttempts);
        setCaptchaToken('');
        setCaptchaReset((v) => v + 1);

        if (signInErr.status === 429 || nextAttempts >= MAX_FAILED_ATTEMPTS) {
          setCooldown(COOLDOWN_SECONDS);
          setFailedAttempts(0);
          throw new Error(`Too many attempts. Locked for ${COOLDOWN_SECONDS}s.`);
        }
        // Generic message prevents email enumeration
        throw new Error('Invalid email or password.');
      }

      setFailedAttempts(0);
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
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Something went wrong. Please try again.');
    } finally {
      setLoading(false);
    }
  }

  async function handleGoogleOAuth() {
    const client = getSupabaseClient();
    if (!client) return;
    setOauthLoading(true);
    setError('');
    try {
      const { error: oauthErr } = await client.auth.signInWithOAuth({
        provider: 'google',
        options: {
          redirectTo: typeof window !== 'undefined' ? `${window.location.origin}/` : undefined,
        },
      });
      if (oauthErr) throw oauthErr;
    } catch (err) {
      setError(
        err instanceof Error
          ? err.message
          : 'Google sign-in is not enabled on this project yet.'
      );
      setOauthLoading(false);
    }
  }

  const verifyTotpValue = useCallback(
    async (cleanCode: string) => {
      const client = getSupabaseClient();
      if (!client || !mfaFactorId || cleanCode.length !== 6) return;

      setLoading(true);
      setError('');
      try {
        const { data: ch, error: chErr } = await client.auth.mfa.challenge({
          factorId: mfaFactorId,
        });
        if (chErr) throw chErr;

        const { error: vErr } = await client.auth.mfa.verify({
          factorId: mfaFactorId,
          challengeId: ch.id,
          code: cleanCode,
        });
        if (vErr) throw new Error('Invalid or expired 6-digit code.');
        router.replace('/');
      } catch (err) {
        setError(err instanceof Error ? err.message : 'Verification failed.');
        setTotpCode('');
      } finally {
        setLoading(false);
      }
    },
    [mfaFactorId, router]
  );

  async function handleVerifyTotp(e: React.FormEvent) {
    e.preventDefault();
    await verifyTotpValue(totpCode.trim());
  }

  return (
    <div className={styles.shell}>
      <button
        type="button"
        onClick={toggleTheme}
        className={styles.themeFab}
        aria-label="Toggle theme"
        title={theme === 'dark' ? 'Switch to Soft Light' : 'Switch to Hyper Dark'}
      >
        {theme === 'dark' ? <Sun size={17} /> : <Moon size={17} />}
      </button>

      {/* Left Brand Panel (Desktop >= 768px) */}
      <aside className={styles.showcase}>
        <div className={styles.showcaseGlow} aria-hidden="true" />
        <div className={styles.showcaseInner}>
          <div className={styles.brand}>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src="/pinchly-icon.png" alt="Pinchly" className={styles.logoImg} />
            <span className={styles.brandName}>Pinchly</span>
          </div>

          <h2 className={styles.showcaseTitle}>
            Turn scattered links into structured notes.
          </h2>
          <p className={styles.showcaseSub}>
            Save YouTube videos, articles, and tools into a private, searchable library synced across every device.
          </p>

          {/* Sleek Preview Card */}
          <div className={styles.previewCard}>
            <div className={styles.previewHead}>
              <span className={styles.previewBadge}>Tech &amp; Tools</span>
              <span className={styles.previewMeta}>YouTube · 8 min read</span>
            </div>
            <h3 className={styles.previewTitle}>Self-Hosted Local Knowledge Workflow</h3>
            <p className={styles.previewSummary}>
              Extract transcripts, key takeaways, and verified official links into one clean, exportable note.
            </p>
            <ul className={styles.previewList}>
              <li>
                <CheckCircle2 size={14} className={styles.previewCheck} />
                <span>Smart Groq / Gemini routing with fallback</span>
              </li>
              <li>
                <CheckCircle2 size={14} className={styles.previewCheck} />
                <span>One-click export to Notion, OneNote &amp; NotebookLM</span>
              </li>
            </ul>
          </div>
        </div>
      </aside>

      {/* Right Auth Panel */}
      <section className={styles.authPane}>
        <div className={styles.card}>
          <div className={styles.mobileBrand}>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src="/pinchly-icon.png" alt="Pinchly" className={styles.logoImg} />
            <span className={styles.brandName}>Pinchly</span>
          </div>

          {mfaStep ? (
            <>
              <div className={styles.otpIcon}>
                <KeyRound size={22} />
              </div>
              <h1 className={styles.title}>Two-step verification</h1>
              <p className={styles.subtitle}>
                Enter the 6-digit code from your authenticator app to unlock your library.
              </p>

              {error && <div className={styles.error}>{error}</div>}

              <form onSubmit={handleVerifyTotp} className={styles.form} noValidate>
                <input
                  type="text"
                  inputMode="numeric"
                  autoComplete="one-time-code"
                  maxLength={6}
                  placeholder="000000"
                  value={totpCode}
                  onChange={(e) => {
                    const next = e.target.value.replace(/\D/g, '').slice(0, 6);
                    setTotpCode(next);
                    if (next.length === 6 && !loading) {
                      verifyTotpValue(next);
                    }
                  }}
                  className={styles.codeInput}
                  aria-label="6-digit verification code"
                />
                <button
                  type="submit"
                  disabled={loading || totpCode.length !== 6}
                  className={styles.primaryBtn}
                >
                  {loading ? <Loader2 size={16} className={styles.spinner} /> : <ShieldCheck size={16} />}
                  <span>Verify &amp; Continue</span>
                </button>
              </form>
            </>
          ) : (
            <>
              {mode === 'forgot' && (
                <button
                  type="button"
                  onClick={() => switchMode('signin')}
                  className={styles.backLink}
                >
                  <ArrowLeft size={14} />
                  <span>Back to sign in</span>
                </button>
              )}

              <h1 className={styles.title}>
                {mode === 'signin'
                  ? 'Welcome back'
                  : mode === 'signup'
                  ? 'Create your account'
                  : 'Reset password'}
              </h1>
              <p className={styles.subtitle}>
                {mode === 'signin'
                  ? 'Sign in to access your private Pinchly library.'
                  : mode === 'signup'
                  ? 'Start saving and structuring links securely.'
                  : 'Enter your email and we will send you a reset link.'}
              </p>

              {error && <div className={styles.error}>{error}</div>}
              {cooldown > 0 && (
                <div className={styles.cooldown}>
                  Too many attempts. Please wait <strong>{cooldown}s</strong> before trying again.
                </div>
              )}
              {message && <div className={styles.success}>{message}</div>}

              <form onSubmit={handleSubmit} className={styles.form} noValidate>
                <div className={styles.field}>
                  <label htmlFor="auth-email" className={styles.label}>
                    Email
                  </label>
                  <input
                    id="auth-email"
                    type="email"
                    autoComplete="email"
                    placeholder="you@example.com"
                    value={email}
                    onChange={(e) => {
                      setEmail(e.target.value);
                      if (emailErr) setEmailErr('');
                    }}
                    className={`${styles.input} ${emailErr ? styles.inputInvalid : ''}`}
                  />
                  {emailErr && <span className={styles.fieldErr}>{emailErr}</span>}
                </div>

                {mode !== 'forgot' && (
                  <div className={styles.field}>
                    <div className={styles.labelRow}>
                      <label htmlFor="auth-password" className={styles.label}>
                        Password
                      </label>
                      {mode === 'signin' && (
                        <button
                          type="button"
                          onClick={() => switchMode('forgot')}
                          className={styles.forgotLink}
                        >
                          Forgot password?
                        </button>
                      )}
                    </div>
                    <div className={styles.pwWrap}>
                      <input
                        id="auth-password"
                        type={showPassword ? 'text' : 'password'}
                        autoComplete={mode === 'signup' ? 'new-password' : 'current-password'}
                        placeholder={mode === 'signup' ? 'At least 8 characters' : 'Enter password'}
                        value={password}
                        onChange={(e) => {
                          setPassword(e.target.value);
                          if (passwordErr) setPasswordErr('');
                        }}
                        className={`${styles.input} ${styles.pwInput} ${
                          passwordErr ? styles.inputInvalid : ''
                        }`}
                      />
                      <button
                        type="button"
                        onClick={() => setShowPassword((v) => !v)}
                        className={styles.eyeBtn}
                        aria-label={showPassword ? 'Hide password' : 'Show password'}
                      >
                        {showPassword ? <EyeOff size={16} /> : <Eye size={16} />}
                      </button>
                    </div>
                    {passwordErr && <span className={styles.fieldErr}>{passwordErr}</span>}

                    {mode === 'signup' && password.length > 0 && (
                      <div className={styles.strengthWrap}>
                        <div className={styles.strengthBars}>
                          {[1, 2, 3, 4].map((lvl) => (
                            <span
                              key={lvl}
                              className={`${styles.strengthBar} ${
                                strength.score >= lvl
                                  ? strength.score <= 1
                                    ? styles.strWeak
                                    : strength.score === 2
                                    ? styles.strFair
                                    : styles.strStrong
                                  : ''
                              }`}
                            />
                          ))}
                        </div>
                        <span className={styles.strengthText}>
                          <strong>{strength.label}</strong> — {strength.hint}
                        </span>
                      </div>
                    )}
                  </div>
                )}

                <TurnstileWidget
                  onVerify={handleVerifyCaptcha}
                  onExpire={handleExpireCaptcha}
                  resetSignal={captchaReset}
                />

                <button
                  type="submit"
                  disabled={loading || cooldown > 0}
                  className={styles.primaryBtn}
                >
                  {loading && <Loader2 size={16} className={styles.spinner} />}
                  <span>
                    {cooldown > 0
                      ? `Wait ${cooldown}s`
                      : mode === 'signin'
                      ? 'Sign In'
                      : mode === 'signup'
                      ? 'Create Account'
                      : 'Send Reset Link'}
                  </span>
                </button>
              </form>

              {mode !== 'forgot' && (
                <>
                  <div className={styles.orRow}>
                    <span className={styles.orLine} />
                    <span className={styles.orText}>or</span>
                    <span className={styles.orLine} />
                  </div>

                  <button
                    type="button"
                    onClick={handleGoogleOAuth}
                    disabled={oauthLoading}
                    className={styles.oauthBtn}
                  >
                    {oauthLoading ? (
                      <Loader2 size={16} className={styles.spinner} />
                    ) : (
                      <svg width="17" height="17" viewBox="0 0 24 24" aria-hidden="true">
                        <path
                          fill="#4285F4"
                          d="M23.49 12.27c0-.79-.07-1.54-.19-2.27H12v4.51h6.47c-.29 1.48-1.14 2.73-2.4 3.58v3h3.86c2.26-2.09 3.56-5.17 3.56-8.82z"
                        />
                        <path
                          fill="#34A853"
                          d="M12 24c3.24 0 5.95-1.08 7.93-2.91l-3.86-3c-1.08.72-2.45 1.16-4.07 1.16-3.13 0-5.78-2.11-6.73-4.96H1.29v3.09C3.26 21.3 7.31 24 12 24z"
                        />
                        <path
                          fill="#FBBC05"
                          d="M5.27 14.29A7.18 7.18 0 0 1 4.9 12c0-.8.14-1.57.37-2.29V6.62H1.29A11.99 11.99 0 0 0 0 12c0 1.94.46 3.77 1.29 5.38l3.98-3.09z"
                        />
                        <path
                          fill="#EA4335"
                          d="M12 4.75c1.77 0 3.35.61 4.6 1.8l3.42-3.42C17.95 1.19 15.24 0 12 0 7.31 0 3.26 2.7 1.29 6.62l3.98 3.09c.95-2.85 3.6-4.96 6.73-4.96z"
                        />
                      </svg>
                    )}
                    <span>Continue with Google</span>
                  </button>

                  <p className={styles.switchRow}>
                    {mode === 'signin' ? (
                      <>
                        New to Pinchly?{' '}
                        <button
                          type="button"
                          onClick={() => switchMode('signup')}
                          className={styles.switchBtn}
                        >
                          Create an account
                        </button>
                      </>
                    ) : (
                      <>
                        Already have an account?{' '}
                        <button
                          type="button"
                          onClick={() => switchMode('signin')}
                          className={styles.switchBtn}
                        >
                          Sign in
                        </button>
                      </>
                    )}
                  </p>
                </>
              )}

              <p className={styles.legal}>
                Protected by RLS &amp; optional 2FA ·{' '}
                <Link href="/privacy" className={styles.legalLink}>
                  Privacy Policy
                </Link>
              </p>
            </>
          )}
        </div>
      </section>
    </div>
  );
}

export default function LoginPage() {
  return (
    <Suspense fallback={<div style={{ padding: 32, textAlign: 'center', color: 'var(--text-secondary)' }}>Loading…</div>}>
      <LoginInner />
    </Suspense>
  );
}
