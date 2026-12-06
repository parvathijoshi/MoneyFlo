import { useState } from 'react';
import { useApp } from '../store';
import { Field, PasswordField, Segmented, ThemeOptions } from '../components';
import { copy } from '../theme';
import type { CurrencyCode, ThemeID } from '../types';

export function AuthScreen() {
  const { signIn, signUp, theme, setAuthTheme } = useApp();
  const [mode, setMode] = useState<'signin' | 'signup'>('signin');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setError(null);
    if (mode === 'signup' && password !== confirmPassword) {
      setError('Passwords do not match.');
      return;
    }
    setBusy(true);
    try {
      if (mode === 'signup') await signUp(email, password);
      else await signIn(email, password);
    } catch (authError) {
      setError(authError instanceof Error ? authError.message : 'Could not sign in.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="auth-shell">
      <div className="auth-card">
        <div className="auth-art">
          <img
            className="auth-couple"
            src={`${import.meta.env.BASE_URL}art/couple.png`}
            alt=""
            aria-hidden="true"
          />
          <div className="auth-art-copy">
            <strong>{copy(theme, 'Your money, together.', 'Run it like a syndicate.')}</strong>
            <span>{copy(theme, 'A private ledger for two.', 'Black, gold, one shared ledger.')}</span>
          </div>
        </div>

        <div className="auth-theme-switch" aria-label="Login theme">
          <button
            type="button"
            className={theme === 'blush' ? 'active' : ''}
            onClick={() => setAuthTheme('blush')}
          >
            Blush
          </button>
          <button
            type="button"
            className={theme === 'neonSyndicate' ? 'active' : ''}
            onClick={() => setAuthTheme('neonSyndicate')}
          >
            Neon Syndicate
          </button>
        </div>

        <div className="auth-tabs">
          <button className={mode === 'signin' ? 'active' : ''} onClick={() => { setMode('signin'); setError(null); setConfirmPassword(''); }}>
            Sign in
          </button>
          <button className={mode === 'signup' ? 'active' : ''} onClick={() => { setMode('signup'); setError(null); setConfirmPassword(''); }}>
            Create account
          </button>
        </div>

        <form className="form-grid" onSubmit={submit}>
          <Field label="Email">
            <input
              type="email"
              autoComplete="email"
              value={email}
              onChange={(event) => setEmail(event.target.value)}
              placeholder="you@example.com"
              required
            />
          </Field>
          <PasswordField
            label="Password"
            value={password}
            onChange={setPassword}
            autoComplete={mode === 'signup' ? 'new-password' : 'current-password'}
          />
          {mode === 'signup' ? (
            <PasswordField
              label="Confirm password"
              value={confirmPassword}
              onChange={setConfirmPassword}
              autoComplete="new-password"
              placeholder="Repeat your password"
            />
          ) : null}
          {error ? <div className="error-banner">{error}</div> : null}
          <button className="primary-button" type="submit" disabled={busy}>
            {busy ? <span className="spinner" /> : null}
            {mode === 'signup' ? 'Create account' : 'Sign in'}
          </button>
        </form>
        <p className="tiny muted" style={{ marginTop: 14 }}>
          Your household data stays in your own Firebase project. Receipt images in the chat stay on the device that
          captured them.
        </p>
      </div>
    </div>
  );
}

export function HouseholdSetupScreen() {
  const { createHousehold, joinHousehold } = useApp();
  const [mode, setMode] = useState<'create' | 'join'>('create');
  const [displayName, setDisplayName] = useState('');
  const [baseCurrency, setBaseCurrency] = useState<CurrencyCode>('CAD');
  const [displayCurrency, setDisplayCurrency] = useState<CurrencyCode>('EUR');
  const [householdID, setHouseholdID] = useState('');
  const [inviteCode, setInviteCode] = useState('');
  const [theme, setTheme] = useState<ThemeID>('blush');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setError(null);
    setBusy(true);
    try {
      if (mode === 'create') {
        await createHousehold(displayName, baseCurrency, displayCurrency, theme);
      } else {
        await joinHousehold(displayName, householdID, inviteCode, displayCurrency, theme);
      }
    } catch (setupError) {
      setError(setupError instanceof Error ? setupError.message : 'Could not set up the household.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="auth-shell">
      <div className="auth-card">
        <div className="auth-art" style={{ height: 140 }}>
          <img
            className="auth-couple"
            src={`${import.meta.env.BASE_URL}art/couple.png`}
            alt=""
            aria-hidden="true"
          />
          <div className="auth-art-copy">
            <strong>Set up your household</strong>
            <span>One shared ledger, two private profiles.</span>
          </div>
        </div>

        <div className="auth-tabs">
          <button className={mode === 'create' ? 'active' : ''} onClick={() => setMode('create')}>
            Create
          </button>
          <button className={mode === 'join' ? 'active' : ''} onClick={() => setMode('join')}>
            Join
          </button>
        </div>

        <form className="form-grid" onSubmit={submit}>
          <Field label="Your display name">
            <input
              value={displayName}
              onChange={(event) => setDisplayName(event.target.value)}
              placeholder="What should your partner see?"
              required
            />
          </Field>

          {mode === 'create' ? (
            <Field label="Household base currency">
              <select value={baseCurrency} onChange={(event) => setBaseCurrency(event.target.value as CurrencyCode)}>
                <option value="CAD">CAD · Canadian Dollar</option>
                <option value="EUR">EUR · Euro</option>
                <option value="INR">INR · Indian Rupee</option>
              </select>
            </Field>
          ) : (
            <>
              <Field label="Household ID">
                <input value={householdID} onChange={(event) => setHouseholdID(event.target.value)} placeholder="Paste the ID" required />
              </Field>
              <Field label="Invite code">
                <input value={inviteCode} onChange={(event) => setInviteCode(event.target.value)} placeholder="8-character code" required />
              </Field>
            </>
          )}

          <Field label="Your display currency">
            <select value={displayCurrency} onChange={(event) => setDisplayCurrency(event.target.value as CurrencyCode)}>
              <option value="EUR">EUR · Euro</option>
              <option value="CAD">CAD · Canadian Dollar</option>
              <option value="INR">INR · Indian Rupee</option>
            </select>
          </Field>

          <Field label="Theme">
            <ThemeOptions value={theme} onChange={setTheme} />
          </Field>

          {error ? <div className="error-banner">{error}</div> : null}
          <button className="primary-button" type="submit" disabled={busy}>
            {busy ? <span className="spinner" /> : null}
            {mode === 'create' ? 'Create household' : 'Join household'}
          </button>
        </form>
      </div>
    </div>
  );
}
