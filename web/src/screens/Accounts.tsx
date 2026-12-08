import { useEffect, useMemo, useState } from 'react';
import { Icon, Modal, ScopeSwitch } from '../components';
import { fetchExchangeRate, useApp } from '../store';
import { copy } from '../theme';
import { formatMoney } from '../money';
import type { Account, AccountType, CurrencyCode } from '../types';

function dateInput(date: Date): string {
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;
}

function fromDateInput(value: string): Date {
  const [year, month, day] = value.split('-').map(Number);
  return new Date(year, (month || 1) - 1, day || 1, 12, 0, 0);
}

const ACCOUNT_TYPES: { value: AccountType; label: string }[] = [
  { value: 'checking', label: 'Checking' },
  { value: 'savings', label: 'Savings' },
  { value: 'cash', label: 'Cash' },
  { value: 'creditCard', label: 'Credit card' },
];

export function AccountsScreen() {
  const {
    theme,
    accounts,
    balances,
    displayCurrency,
    currentMember,
    profileScope,
    scopeOwnerIds,
    deleteAccount,
    transactions,
    transfers,
    adjustments,
  } = useApp();
  const [showAdd, setShowAdd] = useState(false);
  const [editing, setEditing] = useState<Account | null>(null);
  const [totalDisplay, setTotalDisplay] = useState<number | null>(null);
  const scopeSet = new Set(scopeOwnerIds);
  const scopedAccounts = useMemo(
    () => accounts.filter((account) => scopeSet.has(account.ownerId)),
    [accounts, scopeOwnerIds]
  );
  const scopedBalances = useMemo(
    () => balances.filter(({ account }) => scopeSet.has(account.ownerId)),
    [balances, scopeOwnerIds]
  );

  useEffect(() => {
    let cancelled = false;
    const run = async () => {
      let total = 0;
      let complete = true;
      for (const { account, balanceMinor } of scopedBalances) {
        if (account.currency === displayCurrency) {
          total += balanceMinor;
          continue;
        }
        try {
          const rate = await fetchExchangeRate(account.currency, displayCurrency);
          total += Math.round(balanceMinor * rate);
        } catch {
          complete = false;
        }
      }
      if (!cancelled) setTotalDisplay(complete ? total : null);
    };
    void run();
    return () => {
      cancelled = true;
    };
  }, [scopedBalances, displayCurrency]);

  const activity = useMemo(() => {
    const scopedIds = new Set(scopedAccounts.map((account) => account.id));
    const rows: {
      id: string;
      date: Date;
      title: string;
      subtitle: string;
      amountMinor: number;
      currency: CurrencyCode;
    }[] = [];
    for (const transaction of transactions) {
      if (!scopedIds.has(transaction.accountId)) continue;
      const account = accounts.find((item) => item.id === transaction.accountId);
      if (!account) continue;
      rows.push({
        id: `tx-${transaction.id}`,
        date: transaction.date,
        title: transaction.description,
        subtitle: `${account.name} · ${transaction.type}`,
        amountMinor: transaction.type === 'income' ? transaction.amountMinor : -transaction.amountMinor,
        currency: account.currency,
      });
    }
    for (const transfer of transfers) {
      const source = accounts.find((item) => item.id === transfer.sourceAccountId);
      const destination = accounts.find((item) => item.id === transfer.destinationAccountId);
      if (!source || !destination) continue;
      if (scopedIds.has(source.id)) {
        rows.push({
          id: `transfer-out-${transfer.id}`,
          date: transfer.date,
          title: 'Transfer out',
          subtitle: `${source.name} → ${destination.name}`,
          amountMinor: -transfer.sourceAmountMinor,
          currency: source.currency,
        });
      }
      if (scopedIds.has(destination.id)) {
        rows.push({
          id: `transfer-in-${transfer.id}`,
          date: transfer.date,
          title: 'Transfer in',
          subtitle: `${source.name} → ${destination.name}`,
          amountMinor: transfer.destinationAmountMinor,
          currency: destination.currency,
        });
      }
    }
    for (const adjustment of adjustments) {
      if (!scopedIds.has(adjustment.accountId)) continue;
      const account = accounts.find((item) => item.id === adjustment.accountId);
      if (!account) continue;
      rows.push({
        id: `adj-${adjustment.id}`,
        date: adjustment.date,
        title: adjustment.note ?? 'Account adjustment',
        subtitle: `${account.name} · adjustment`,
        amountMinor: adjustment.amountMinor,
        currency: account.currency,
      });
    }
    return rows.sort((a, b) => b.date.getTime() - a.date.getTime()).slice(0, 10);
  }, [accounts, adjustments, scopedAccounts, transactions, transfers]);

  const remove = async (account: Account) => {
    if (!window.confirm(`Delete ${account.name}? This cannot be undone.`)) return;
    try {
      await deleteAccount(account.id);
    } catch (error) {
      window.alert(error instanceof Error ? error.message : 'Could not delete this account.');
    }
  };

  return (
    <>
      <div className="section-head" style={{ marginTop: 18 }}>
        <div>
          <div className="eyebrow">ACCOUNTS</div>
          <h2 style={{ margin: '4px 0 0', fontSize: 24 }}>Accounts</h2>
        </div>
        {profileScope !== 'partner' ? (
          <button className="icon-button" onClick={() => setShowAdd(true)} aria-label="New account">
            <Icon name="plus" size={18} />
          </button>
        ) : null}
      </div>

      <ScopeSwitch />

      <div
        className="card"
        style={{
          padding: 20,
          marginTop: 14,
          background: 'linear-gradient(135deg, var(--primary), var(--primary-deep))',
          borderColor: 'transparent',
          color: theme === 'neonSyndicate' ? '#08080a' : '#fff',
        }}
      >
        <div className="eyebrow" style={{ color: theme === 'neonSyndicate' ? 'rgba(0,0,0,.62)' : 'rgba(255,255,255,.72)' }}>
          {profileScope === 'household' ? 'HOUSEHOLD BALANCE' : profileScope === 'partner' ? 'PARTNER BALANCE' : 'YOUR BALANCE'}
        </div>
        <div style={{ fontSize: 34, fontWeight: 760, letterSpacing: '-0.03em', marginTop: 5, fontVariantNumeric: 'tabular-nums' }}>
          {totalDisplay == null ? '—' : formatMoney(totalDisplay, displayCurrency)}
        </div>
        <div className="tiny" style={{ marginTop: 5, opacity: 0.7 }}>
          Across {scopedAccounts.length} {scopedAccounts.length === 1 ? 'account' : 'accounts'}
        </div>
      </div>

      <div className="list" style={{ marginTop: 16 }}>
        {scopedAccounts.length === 0 ? (
          <div className="card empty">No accounts yet. Add your first account.</div>
        ) : (
          scopedAccounts.map((account) => {
            const balance = balances.find((item) => item.account.id === account.id)?.balanceMinor ?? account.openingBalanceMinor;
            const canEdit = account.ownerId === currentMember?.id;
            return (
              <div className="row" key={account.id}>
                <span className="icon-tile symbol"><Icon name="building" size={17} /></span>
                <span className="row-main">
                  <span className="row-title">{account.name}</span>
                  <span className="row-sub">{ACCOUNT_TYPES.find((type) => type.value === account.type)?.label} · {account.ownerId === currentMember?.id ? 'You' : 'Partner'}</span>
                </span>
                <span style={{ textAlign: 'right' }}>
                  <span className="row-amount">{formatMoney(balance, account.currency)}</span>
                  {canEdit ? (
                    <span style={{ display: 'flex', gap: 8, justifyContent: 'flex-end', marginTop: 6 }}>
                      <button className="link-button" onClick={() => setEditing(account)}>Edit</button>
                      <button className="link-button" style={{ color: 'var(--expense)' }} onClick={() => remove(account)}>Delete</button>
                    </span>
                  ) : null}
                </span>
              </div>
            );
          })
        )}
      </div>


      {activity.length > 0 ? (
        <section className="section">
          <div className="section-head"><h2>Recent account activity</h2></div>
          <div className="list">
            {activity.map((item) => (
              <div className="row" key={item.id}>
                <span className="icon-tile symbol"><Icon name="moves" size={17} /></span>
                <span className="row-main">
                  <span className="row-title">{item.title}</span>
                  <span className="row-sub">{item.date.toLocaleDateString()} · {item.subtitle}</span>
                </span>
                <span className="row-amount" style={{ color: item.amountMinor >= 0 ? 'var(--income)' : 'var(--expense)' }}>
                  {item.amountMinor >= 0 ? '+' : '−'}{formatMoney(Math.abs(item.amountMinor), item.currency)}
                </span>
              </div>
            ))}
          </div>
        </section>
      ) : null}

      {showAdd ? <AccountModal onClose={() => setShowAdd(false)} /> : null}
      {editing ? <AccountModal account={editing} onClose={() => setEditing(null)} /> : null}
    </>
  );
}

function AccountModal({ account, onClose }: { account?: Account; onClose: () => void }) {
  const { addAccount, updateAccount, theme } = useApp();
  const [name, setName] = useState(account?.name ?? '');
  const [type, setType] = useState<AccountType>(account?.type ?? 'checking');
  const [currency, setCurrency] = useState<CurrencyCode>(account?.currency ?? 'CAD');
  const [opening, setOpening] = useState(account ? String(account.openingBalanceMinor / 100) : '');
  const [openingDate, setOpeningDate] = useState(
    dateInput(account?.openingDate ?? account?.createdAt ?? new Date())
  );
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setError(null);
    setBusy(true);
    try {
      const value = Number.parseFloat(opening || '0');
      if (!Number.isFinite(value)) throw new Error('Enter a valid opening balance.');
      const openingBalanceMinor = Math.round(value * 100);
      if (account) {
        await updateAccount(account.id, { name, type, openingBalanceMinor, openingDate: fromDateInput(openingDate) });
      } else {
        await addAccount({ name, type, currency, openingBalanceMinor, openingDate: fromDateInput(openingDate) });
      }
      onClose();
    } catch (submitError) {
      setError(submitError instanceof Error ? submitError.message : 'Could not save this account.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <Modal title={account ? 'Edit account' : 'New account'} onClose={onClose}>
      <form className="form-grid" onSubmit={submit}>
        <div className="field">
          <label>Name</label>
          <input value={name} onChange={(event) => setName(event.target.value)} placeholder="Everyday checking" required />
        </div>
        <div className="field-row">
          <div className="field">
            <label>Type</label>
            <select value={type} onChange={(event) => setType(event.target.value as AccountType)}>
              {ACCOUNT_TYPES.map((option) => (
                <option key={option.value} value={option.value}>{option.label}</option>
              ))}
            </select>
          </div>
          <div className="field">
            <label>Currency</label>
            <select value={currency} onChange={(event) => setCurrency(event.target.value as CurrencyCode)} disabled={Boolean(account)}>
              <option value="CAD">CAD</option>
              <option value="EUR">EUR</option>
              <option value="INR">INR</option>
            </select>
          </div>
        </div>
        <div className="field">
          <label>Opening balance</label>
          <input type="number" inputMode="decimal" step="0.01" value={opening} onChange={(event) => setOpening(event.target.value)} placeholder="0.00" />
        </div>
        <div className="field">
          <label>Opening balance date</label>
          <input type="date" value={openingDate} onChange={(event) => setOpeningDate(event.target.value)} required />
          <div className="tiny muted" style={{ marginTop: 6 }}>
            Transactions before this date stay in the ledger but do not change this account balance.
          </div>
        </div>
        {error ? <div className="error-banner">{error}</div> : null}
        <button className="primary-button" type="submit" disabled={busy}>
          {busy ? <span className="spinner" /> : null}
          Save account
        </button>
      </form>
    </Modal>
  );
}
