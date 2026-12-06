import { useState } from 'react';
import { Icon, Modal, ThemeOptions } from '../components';
import { useApp } from '../store';
import { categoryEmoji, categoryName, copy } from '../theme';
import type { CurrencyCode, EntryType } from '../types';

export function MoreScreen({
  onNavigate,
  onChat,
}: {
  onNavigate: (screen: string) => void;
  onChat: () => void;
}) {
  const { theme, household, currentMember, partner, user } = useApp();
  const rows: { id: string; label: string; icon: 'chat' | 'empire' | 'calendar' | 'card' | 'building' | 'wallet' | 'settings' | 'target'; action?: () => void }[] = [
    { id: 'chat', label: copy(theme, 'Money Chat', 'The Wire'), icon: 'chat', action: onChat },
    { id: 'summaries', label: copy(theme, 'Money Tea', 'The Playbook'), icon: 'empire' },
    { id: 'bills', label: copy(theme, 'Bills', 'Bills'), icon: 'calendar' },
    { id: 'receivables', label: copy(theme, 'Collections', 'Collections'), icon: 'wallet' },
    { id: 'loans', label: copy(theme, 'Damage Control', 'Damage Report'), icon: 'card' },
    { id: 'goals', label: copy(theme, 'Dream Funds', 'Stack Season'), icon: 'target' },
    { id: 'accounts', label: copy(theme, 'Money Pots', 'Stashes'), icon: 'building' },
    { id: 'categories', label: 'Categories', icon: 'settings' },
    { id: 'settings', label: copy(theme, 'The Crib', 'The Crib'), icon: 'settings' },
  ];

  return (
    <>
      <div className="section-head" style={{ marginTop: 18 }}>
        <div>
          <div className="eyebrow">HOUSEHOLD</div>
          <h2 style={{ margin: '4px 0 0', fontSize: 24 }}>More</h2>
        </div>
      </div>
      <div className="card" style={{ padding: 16, marginTop: 12 }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
          <span className="avatar">{(currentMember?.displayName ?? 'M').slice(0, 1).toUpperCase()}</span>
          <span style={{ flex: 1 }}>
            <strong style={{ display: 'block', fontSize: 14 }}>{currentMember?.displayName ?? 'You'}</strong>
            <span className="tiny muted">{user?.email ?? ''} · {partner ? `with ${partner.displayName}` : 'waiting for partner'}</span>
          </span>
          <span className="tiny muted">{household?.baseCurrency ?? 'CAD'}</span>
        </div>
      </div>
      <div className="list" style={{ marginTop: 14 }}>
        {rows.map((row) => (
          <button
            className="row"
            key={row.id}
            onClick={() => (row.action ? row.action() : onNavigate(row.id))}
            style={{ textAlign: 'left', width: '100%' }}
          >
            <span className="icon-tile symbol"><Icon name={row.icon} size={17} /></span>
            <span className="row-main"><span className="row-title">{row.label}</span></span>
            <Icon name="chevron" size={15} />
          </button>
        ))}
      </div>
    </>
  );
}

export function SettingsScreen({ onNavigate }: { onNavigate: (screen: string) => void }) {
  const {
    theme,
    setTheme,
    displayCurrency,
    setDisplayCurrency,
    currentMember,
    partner,
    toggleReminders,
    household,
    createInvite,
    signOut,
    setPassword,
    user,
  } = useApp();
  const [inviteEmail, setInviteEmail] = useState('');
  const [inviteMessage, setInviteMessage] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [newPassword, setNewPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [passwordMessage, setPasswordMessage] = useState<string | null>(null);
  const [passwordError, setPasswordError] = useState<string | null>(null);
  const [passwordBusy, setPasswordBusy] = useState(false);
  const hasPassword = user?.providerData.some((provider) => provider.providerId === 'password') ?? false;

  const savePassword = async (event: React.FormEvent) => {
    event.preventDefault();
    setPasswordError(null);
    setPasswordMessage(null);
    if (newPassword.length < 6) {
      setPasswordError('Use at least 6 characters.');
      return;
    }
    if (newPassword !== confirmPassword) {
      setPasswordError('The passwords do not match.');
      return;
    }
    setPasswordBusy(true);
    try {
      await setPassword(newPassword);
      setNewPassword('');
      setConfirmPassword('');
      setPasswordMessage(
        hasPassword
          ? 'Password updated.'
          : 'Password saved. You can now use email and password to sign in, including on the native iOS app.'
      );
    } catch (passwordSaveError) {
      setPasswordError(passwordSaveError instanceof Error ? passwordSaveError.message : 'Could not save this password.');
    } finally {
      setPasswordBusy(false);
    }
  };

  const invite = async (event: React.FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    setInviteMessage(null);
    try {
      const created = await createInvite(inviteEmail);
      setInviteMessage(`Invite code: ${created.code}`);
      setInviteEmail('');
    } catch (inviteError) {
      setError(inviteError instanceof Error ? inviteError.message : 'Could not create an invite.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <>
      <div className="section-head" style={{ marginTop: 18, paddingTop: 'env(safe-area-inset-top)' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
          <button className="icon-button ghost" onClick={() => onNavigate('more')} aria-label="Back">
            <Icon name="chevron" size={18} />
          </button>
          <div>
            <div className="eyebrow">PREFERENCES</div>
            <h2 style={{ margin: '3px 0 0', fontSize: 24 }}>{copy(theme, 'Vibe Settings', 'The Crib')}</h2>
          </div>
        </div>
      </div>

      <section className="section">
        <div className="section-head"><h2>Your look</h2></div>
        <ThemeOptions value={theme} onChange={(next) => void setTheme(next)} />
      </section>

      <section className="section">
        <div className="section-head"><h2>Your money</h2></div>
        <div className="card" style={{ padding: 15 }}>
          <div className="field">
            <label>Display currency</label>
            <select value={displayCurrency} onChange={(event) => void setDisplayCurrency(event.target.value as CurrencyCode)}>
              <option value="CAD">CAD · Canadian Dollar</option>
              <option value="EUR">EUR · Euro</option>
              <option value="INR">INR · Indian Rupee</option>
            </select>
          </div>
          <div className="tiny muted" style={{ marginTop: 8 }}>
            Household base: {household?.baseCurrency ?? 'CAD'} · shared amounts are converted for display only.
          </div>
          <label style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginTop: 14, gap: 12 }}>
            <span style={{ fontSize: 13 }}>Budget alerts</span>
            <input
              type="checkbox"
              checked={currentMember?.remindersEnabled ?? true}
              onChange={(event) => void toggleReminders(event.target.checked)}
            />
          </label>
        </div>
      </section>

      {!partner ? (
      <section className="section">
        <div className="section-head"><h2>Invite your partner</h2></div>
        <div className="card" style={{ padding: 15 }}>
          <div className="tiny muted" style={{ marginBottom: 10 }}>
            Household ID: <strong style={{ color: 'var(--text)' }}>{household?.id}</strong>
          </div>
          <form className="form-grid" onSubmit={invite}>
            <div className="field">
              <label>Partner’s email</label>
              <input type="email" value={inviteEmail} onChange={(event) => setInviteEmail(event.target.value)} placeholder="partner@example.com" required />
            </div>
            {inviteMessage ? <div className="info-banner">{inviteMessage}</div> : null}
            {error ? <div className="error-banner">{error}</div> : null}
            <button className="secondary-button" type="submit" disabled={busy || !inviteEmail.trim()}>
              {busy ? <span className="spinner" /> : null}
              Create invite code
            </button>
          </form>
        </div>
      </section>
      ) : (
        <section className="section">
          <div className="section-head"><h2>Household</h2></div>
          <div className="card" style={{ padding: 15 }}>
            <div className="tiny muted">
              You and {partner.displayName} share this household. Your private chats stay private.
            </div>
          </div>
        </section>
      )}

      <section className="section">
        <div className="section-head"><h2>Sign-in password</h2></div>
        <div className="card" style={{ padding: 15 }}>
          <div className="tiny muted" style={{ marginBottom: 10 }}>
            {hasPassword
              ? 'Change the password used for email sign-in.'
              : 'Add a password so this Google account can also sign in to the native iOS app with email and password.'}
          </div>
          <form className="form-grid" onSubmit={savePassword}>
            <div className="field">
              <label>{hasPassword ? 'New password' : 'Create a password'}</label>
              <input
                type="password"
                autoComplete="new-password"
                value={newPassword}
                onChange={(event) => setNewPassword(event.target.value)}
                placeholder="At least 6 characters"
              />
            </div>
            <div className="field">
              <label>Confirm password</label>
              <input
                type="password"
                autoComplete="new-password"
                value={confirmPassword}
                onChange={(event) => setConfirmPassword(event.target.value)}
                placeholder="Repeat it"
              />
            </div>
            {passwordMessage ? <div className="info-banner">{passwordMessage}</div> : null}
            {passwordError ? <div className="error-banner">{passwordError}</div> : null}
            <button className="secondary-button" type="submit" disabled={passwordBusy || !newPassword}>
              {passwordBusy ? <span className="spinner" /> : null}
              Save password
            </button>
          </form>
        </div>
      </section>

      <section className="section">
        <div className="section-head"><h2>Account</h2></div>
        <div className="card" style={{ padding: 15 }}>
          <div className="tiny muted">Signed in as {user?.email ?? 'unknown'}</div>
          <button className="danger-button" style={{ marginTop: 12, width: '100%' }} onClick={() => void signOut()}>
            Sign out
          </button>
        </div>
      </section>

      <div className="tiny muted" style={{ textAlign: 'center', marginTop: 24 }}>
        MoneyFlo PWA · photography via Unsplash.
      </div>
    </>
  );
}

export function CategoriesScreen({ onBack }: { onBack: () => void }) {
  const { theme, categories, currentMember, deleteCategory, addCategory } = useApp();
  const [showAdd, setShowAdd] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const remove = async (id: string) => {
    if (!window.confirm('Delete this category?')) return;
    try {
      await deleteCategory(id);
    } catch (deleteError) {
      setError(deleteError instanceof Error ? deleteError.message : 'Could not delete this category.');
    }
  };

  return (
    <>
      <div className="section-head" style={{ marginTop: 18, paddingTop: 'env(safe-area-inset-top)' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
          <button className="icon-button ghost" onClick={onBack} aria-label="Back">
            <Icon name="chevron" size={18} />
          </button>
          <div>
            <div className="eyebrow">HOUSEHOLD</div>
            <h2 style={{ margin: '3px 0 0', fontSize: 24 }}>Categories</h2>
          </div>
        </div>
        <button className="icon-button" onClick={() => setShowAdd(true)} aria-label="Add category">
          <Icon name="plus" size={18} />
        </button>
      </div>
      {error ? <div className="error-banner">{error}</div> : null}
      <div className="list" style={{ marginTop: 14 }}>
        {categories.map((category) => (
          <div className="row" key={category.id}>
            <span className="icon-tile">{categoryEmoji(category)}</span>
            <span className="row-main">
              <span className="row-title">{categoryName(category, theme)}</span>
              <span className="row-sub">{category.type} · {category.isDefault ? 'Shared' : 'Custom'}</span>
            </span>
            {!category.isDefault && category.ownerId === currentMember?.id ? (
              <button className="link-button" style={{ color: 'var(--expense)' }} onClick={() => void remove(category.id)}>
                Delete
              </button>
            ) : null}
          </div>
        ))}
      </div>
      {showAdd ? <AddCategoryModal onClose={() => setShowAdd(false)} /> : null}
    </>
  );
}

function AddCategoryModal({ onClose }: { onClose: () => void }) {
  const { addCategory } = useApp();
  const [name, setName] = useState('');
  const [type, setType] = useState<EntryType>('expense');
  const [emoji, setEmoji] = useState('🏷️');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      await addCategory({ name, type, emoji });
      onClose();
    } catch (submitError) {
      setError(submitError instanceof Error ? submitError.message : 'Could not save this category.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <Modal title="New category" onClose={onClose}>
      <form className="form-grid" onSubmit={submit}>
        <div className="field">
          <label>Name</label>
          <input value={name} onChange={(event) => setName(event.target.value)} placeholder="Pets" required />
        </div>
        <div className="field">
          <label>Type</label>
          <div className="segmented">
            <button type="button" className={type === 'expense' ? 'active' : ''} onClick={() => setType('expense')}>Expense</button>
            <button type="button" className={type === 'income' ? 'active' : ''} onClick={() => setType('income')}>Income</button>
          </div>
        </div>
        <div className="field">
          <label>Emoji</label>
          <input value={emoji} onChange={(event) => setEmoji(event.target.value)} maxLength={4} />
        </div>
        {error ? <div className="error-banner">{error}</div> : null}
        <button className="primary-button" type="submit" disabled={busy}>
          {busy ? <span className="spinner" /> : null}
          Save category
        </button>
      </form>
    </Modal>
  );
}
