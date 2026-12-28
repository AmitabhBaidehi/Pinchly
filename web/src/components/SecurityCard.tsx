'use client';

import { useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import { LogOut, ShieldCheck, Trash2 } from 'lucide-react';
import { getSupabaseClient, isSupabaseConfigured } from '@/lib/supabase';
import styles from './SecurityCard.module.css';

export function SecurityCard() {
  const router = useRouter();
  const [email, setEmail] = useState('');
  const [factorId, setFactorId] = useState<string | null>(null);
  const [enrolling, setEnrolling] = useState(false);
  const [pendingFactorId, setPendingFactorId] = useState<string | null>(null);
  const [qrCode, setQrCode] = useState('');
  const [secret, setSecret] = useState('');
  const [code, setCode] = useState('');
  const [msg, setMsg] = useState('');
  const [err, setErr] = useState('');

  async function refreshStatus() {
    const client = getSupabaseClient();
    if (!client) return;
    const { data: userData } = await client.auth.getUser();
    setEmail(userData.user?.email || '');

    const { data: factors } = await client.auth.mfa.listFactors();
    const verified = factors?.totp?.find((f) => f.status === 'verified');
    setFactorId(verified?.id || null);
  }

  useEffect(() => {
    if (isSupabaseConfigured()) {
      refreshStatus();
    }
  }, []);

  if (!isSupabaseConfigured()) return null;

  async function startEnroll() {
    const client = getSupabaseClient();
    if (!client) return;
    setErr('');
    setMsg('');
    setEnrolling(true);

    const { data, error } = await client.auth.mfa.enroll({
      factorType: 'totp',
      friendlyName: 'Microsoft / Authenticator App',
    });

    if (error) {
      setErr(error.message);
      setEnrolling(false);
      return;
    }

    setPendingFactorId(data.id);
    setQrCode(data.totp.qr_code);
    setSecret(data.totp.secret);
  }

  async function verifyEnroll() {
    const client = getSupabaseClient();
    if (!client || !pendingFactorId) return;
    setErr('');
    const { data: ch, error: chErr } = await client.auth.mfa.challenge({
      factorId: pendingFactorId,
    });
    if (chErr) {
      setErr(chErr.message);
      return;
    }
    const { error: vErr } = await client.auth.mfa.verify({
      factorId: pendingFactorId,
      challengeId: ch.id,
      code: code.trim(),
    });
    if (vErr) {
      setErr(vErr.message);
      return;
    }

    setEnrolling(false);
    setPendingFactorId(null);
    setQrCode('');
    setSecret('');
    setCode('');
    setMsg('2-Step Verification enabled! Your authenticator app is now linked.');
    await refreshStatus();
  }

  async function removeMfa() {
    const client = getSupabaseClient();
    if (!client || !factorId) return;
    if (!window.confirm('Disable 2-Step Verification on your account?')) return;
    const { error } = await client.auth.mfa.unenroll({ factorId });
    if (error) {
      setErr(error.message);
      return;
    }
    setMsg('2-Step Verification removed.');
    await refreshStatus();
  }

  async function signOut() {
    const client = getSupabaseClient();
    if (!client) return;
    await client.auth.signOut();
    router.replace('/login');
  }

  return (
    <section className={styles.group}>
      <h2 className="sectionLabel">Account &amp; 2FA Security</h2>
      <div className={styles.card}>
        <div className={styles.rowBetween}>
          <div>
            <div className={styles.title}>{email || 'Signed in'}</div>
            <div className={styles.sub}>
              {factorId ? 'Authenticator 2FA Enabled' : '2FA not enabled yet'}
            </div>
          </div>
          <span className={factorId ? styles.okBadge : styles.warnBadge}>
            {factorId ? 'Protected' : 'Add 2FA'}
          </span>
        </div>

        {err && <div className={styles.error}>{err}</div>}
        {msg && <div className={styles.success}>{msg}</div>}

        {enrolling && qrCode ? (
          <div className={styles.enrollBox}>
            <p className={styles.helper}>
              Open <strong>Microsoft Authenticator</strong> (or Google Authenticator / Apple Passwords), scan this QR code, then enter the 6-digit code:
            </p>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={qrCode} alt="TOTP QR code" className={styles.qr} />
            <code className={styles.secret}>Manual key: {secret}</code>
            <input
              type="text"
              inputMode="numeric"
              maxLength={6}
              placeholder="6-digit code"
              value={code}
              onChange={(e) => setCode(e.target.value.replace(/\D/g, '').slice(0, 6))}
              className={styles.codeInput}
            />
            <div className={styles.btnRow}>
              <button
                type="button"
                onClick={verifyEnroll}
                disabled={code.length !== 6}
                className={styles.primaryBtn}
              >
                Verify &amp; Enable
              </button>
              <button
                type="button"
                onClick={() => {
                  setEnrolling(false);
                  setQrCode('');
                  setCode('');
                }}
                className={styles.ghostBtn}
              >
                Cancel
              </button>
            </div>
          </div>
        ) : (
          <div className={styles.btnRow}>
            {!factorId ? (
              <button type="button" onClick={startEnroll} className={styles.primaryBtn}>
                <ShieldCheck size={16} />
                <span>Enable Authenticator 2FA</span>
              </button>
            ) : (
              <button type="button" onClick={removeMfa} className={styles.ghostBtn}>
                <Trash2 size={15} />
                <span>Disable 2FA</span>
              </button>
            )}
            <button type="button" onClick={signOut} className={styles.dangerBtn}>
              <LogOut size={15} />
              <span>Sign Out</span>
            </button>
          </div>
        )}
      </div>
    </section>
  );
}
