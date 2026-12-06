import { useMemo, useState } from 'react';
import { Icon, Modal, Progress, ScopeSwitch } from '../components';
import { useApp } from '../store';
import { categoryEmoji, categoryName, copy } from '../theme';
import { formatMoney, householdBudgetProgress, monthKey, monthLabel, personalBudgetProgress } from '../money';

export function BudgetsScreen() {
  const {
    theme,
    budgets,
    transactions,
    categories,
    scopeOwnerIds,
    profileScope,
    addBudget,
    displayAmount,
    displayCurrency,
  } = useApp();
  const [showAdd, setShowAdd] = useState(false);
  const month = monthKey(new Date());
  const personal = useMemo(
    () => personalBudgetProgress(budgets, transactions, categories, scopeOwnerIds, month),
    [budgets, transactions, categories, scopeOwnerIds, month]
  );
  const household = useMemo(
    () => householdBudgetProgress(budgets, transactions, categories, month).filter((progress) => progress.limitMinor > 0),
    [budgets, transactions, categories, month]
  );

  return (
    <>
      <div className="section-head" style={{ marginTop: 18 }}>
        <div>
          <div className="eyebrow">{monthLabel(month)}</div>
          <h2 style={{ margin: '4px 0 0', fontSize: 24 }}>{copy(theme, 'Coin Control', 'Budget Control')}</h2>
        </div>
        <button className="icon-button" onClick={() => setShowAdd(true)} aria-label="New budget">
          <Icon name="plus" size={18} />
        </button>
      </div>
      <ScopeSwitch />

      <div className="list" style={{ marginTop: 16 }}>
        {profileScope === 'household' ? (
          household.length === 0 ? (
            <div className="card empty">
              <div className="empty-icon"><Icon name="budgets" size={24} /></div>
              No shared rules yet. Set a personal budget first.
            </div>
          ) : (
            household.map((progress) => (
              <div className="card" style={{ padding: 15 }} key={progress.categoryId}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                  <strong style={{ fontSize: 14 }}>{progress.categoryName}</strong>
                  <span className="tiny" style={{ color: progress.isOverBudget ? 'var(--expense)' : 'var(--muted)' }}>
                    {Math.round(progress.percentUsed * 100)}%
                  </span>
                </div>
                <div style={{ margin: '9px 0' }}>
                  <Progress value={progress.percentUsed} danger={progress.isOverBudget} />
                </div>
                <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 11, color: 'var(--muted)' }}>
                  <span>Spent {formatMoney(displayAmount(progress.spentMinor).amountMinor, displayCurrency)}</span>
                  <span>Limit {formatMoney(displayAmount(progress.limitMinor).amountMinor, displayCurrency)}</span>
                </div>
              </div>
            ))
          )
        ) : personal.length === 0 ? (
          <div className="card empty">
            <div className="empty-icon"><Icon name="budgets" size={24} /></div>
            <strong style={{ color: 'var(--text)' }}>No rules yet</strong>
            <div style={{ marginTop: 5 }}>{copy(theme, 'Set a monthly limit to keep spending in check.', 'Set a monthly limit and keep the line.')}</div>
          </div>
        ) : (
          personal.map((progress) => (
            <div className="card" style={{ padding: 15 }} key={progress.budget.id}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 10 }}>
                <span style={{ display: 'flex', alignItems: 'center', gap: 9 }}>
                  <span className="icon-tile" style={{ width: 30, height: 30, flexBasis: 30, fontSize: 15 }}>
                    {categoryEmoji(progress.category)}
                  </span>
                  <strong style={{ fontSize: 14 }}>{categoryName(progress.category, theme)}</strong>
                </span>
                <span className="tiny" style={{ color: progress.isOverBudget ? 'var(--expense)' : 'var(--muted)' }}>
                  {Math.round(progress.percentUsed * 100)}%
                </span>
              </div>
              <div style={{ margin: '10px 0' }}>
                <Progress value={progress.percentUsed} danger={progress.isOverBudget} />
              </div>
              <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 11, color: 'var(--muted)' }}>
                <span>Spent {formatMoney(displayAmount(progress.spentMinor).amountMinor, displayCurrency)}</span>
                {progress.isOverBudget ? (
                  <span style={{ color: 'var(--expense)' }}>
                    Over by {formatMoney(displayAmount(progress.overspendMinor).amountMinor, displayCurrency)}
                  </span>
                ) : (
                  <span>Left {formatMoney(displayAmount(progress.remainingMinor).amountMinor, displayCurrency)}</span>
                )}
              </div>
            </div>
          ))
        )}
      </div>

      {showAdd ? <AddBudgetModal month={month} onClose={() => setShowAdd(false)} /> : null}
    </>
  );
}

function AddBudgetModal({ month, onClose }: { month: string; onClose: () => void }) {
  const { categories, addBudget, theme, household } = useApp();
  const baseCurrency = household?.baseCurrency ?? 'CAD';
  const expenseCategories = categories.filter((category) => category.type === 'expense' && category.active);
  const [categoryId, setCategoryId] = useState(expenseCategories[0]?.id ?? '');
  const [limit, setLimit] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setError(null);
    setBusy(true);
    try {
      const value = Number.parseFloat(limit);
      if (!Number.isFinite(value) || value <= 0) throw new Error('Enter a limit greater than zero.');
      await addBudget(categoryId, Math.round(value * 100), month);
      onClose();
    } catch (submitError) {
      setError(submitError instanceof Error ? submitError.message : 'Could not save this budget.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <Modal title={copy(theme, 'New coin rule', 'New rule')} onClose={onClose}>
      <form className="form-grid" onSubmit={submit}>
        <div className="field">
          <label>Category</label>
          <select value={categoryId} onChange={(event) => setCategoryId(event.target.value)}>
            {expenseCategories.map((category) => (
              <option key={category.id} value={category.id}>
                {categoryEmoji(category)} {category.name}
              </option>
            ))}
          </select>
        </div>
        <div className="field">
          <label>Monthly limit ({baseCurrency})</label>
          <input type="number" inputMode="decimal" step="0.01" value={limit} onChange={(event) => setLimit(event.target.value)} placeholder="0.00" required />
        </div>
        {error ? <div className="error-banner">{error}</div> : null}
        <button className="primary-button" type="submit" disabled={busy}>
          {busy ? <span className="spinner" /> : null}
          Save rule
        </button>
      </form>
    </Modal>
  );
}
