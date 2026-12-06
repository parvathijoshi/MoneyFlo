import { useEffect, useMemo, useState } from 'react';
import { Icon, Modal, Progress, ScopeSwitch } from '../components';
import { fetchExchangeRate, useApp } from '../store';
import { categoryEmoji, categoryName, copy, goalEmoji } from '../theme';
import {
  addMonths,
  billCurrentDueDate,
  billStatus,
  categoryBreakdown,
  formatMoney,
  goalProgress,
  goalStatus,
  loanProjection,
  monthKey,
  monthLabel,
  monthTotals,
  receivableOutstanding,
  requiredMonthlyForTarget,
  shiftMonth,
} from '../money';
import type { Bill, BillRecurrence, CurrencyCode, EntryType, Loan, Receivable } from '../types';

function monthsBetween(start: Date, end: Date): number {
  return Math.max(1, (end.getFullYear() - start.getFullYear()) * 12 + (end.getMonth() - start.getMonth()));
}

function dateInput(date: Date): string {
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;
}

function fromInput(value: string): Date {
  const [year, month, day] = value.split('-').map(Number);
  return new Date(year, (month || 1) - 1, day || 1);
}

/* ----------------------------- Summaries ----------------------------- */

export function SummariesScreen() {
  const {
    theme,
    transactions,
    categories,
    budgets,
    scopeOwnerIds,
    displayAmount,
    displayCurrency,
    profileScope,
  } = useApp();
  const [month, setMonth] = useState(monthKey(new Date()));
  const totals = monthTotals(transactions, scopeOwnerIds, month);
  const breakdown = categoryBreakdown(transactions, categories, scopeOwnerIds, month);
  const limits = new Map<string, number>();
  for (const budget of budgets.filter((item) => item.month === month)) {
    if (profileScope === 'me' && budget.ownerId !== scopeOwnerIds[0]) continue;
    if (profileScope === 'partner' && budget.ownerId !== scopeOwnerIds[0]) continue;
    limits.set(budget.categoryId, (limits.get(budget.categoryId) ?? 0) + budget.limitMinor);
  }
  const months = Array.from({ length: 6 }, (_, index) => shiftMonth(month, index - 5));
  const history = months.map((key) => ({ key, ...monthTotals(transactions, scopeOwnerIds, key) }));
  const maxHistory = Math.max(1, ...history.map((item) => item.incomeMinor + item.expenseMinor));

  return (
    <>
      <div className="section-head" style={{ marginTop: 18 }}>
        <div>
          <div className="eyebrow">INSIGHTS</div>
          <h2 style={{ margin: '4px 0 0', fontSize: 24 }}>{copy(theme, 'Money Tea', 'The Playbook')}</h2>
        </div>
      </div>
      <ScopeSwitch />

      <div className="card" style={{ padding: 15, marginTop: 14, display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
        <button className="icon-button ghost" onClick={() => setMonth(shiftMonth(month, -1))} aria-label="Previous month">
          <Icon name="chevron" size={17} style={{ transform: 'rotate(180deg)' }} />
        </button>
        <div style={{ textAlign: 'center' }}>
          <strong style={{ display: 'block', fontSize: 15 }}>{monthLabel(month)}</strong>
          <span className="tiny muted">{profileScope} view · {displayCurrency}</span>
        </div>
        <button className="icon-button ghost" onClick={() => setMonth(shiftMonth(month, 1))} disabled={month === monthKey(new Date())} aria-label="Next month">
          <Icon name="chevron" size={17} />
        </button>
      </div>

      <div className="stat-grid" style={{ marginTop: 12 }}>
        <div className="card stat">
          <span className="stat-label">{copy(theme, 'Cash in', 'Stacked')}</span>
          <span className="stat-value income">{formatMoney(displayAmount(totals.incomeMinor).amountMinor, displayCurrency)}</span>
        </div>
        <div className="card stat">
          <span className="stat-label">{copy(theme, 'Spent', 'Burned')}</span>
          <span className="stat-value expense">{formatMoney(displayAmount(totals.expenseMinor).amountMinor, displayCurrency)}</span>
        </div>
        <div className="card stat">
          <span className="stat-label">{copy(theme, 'Leftover', 'Left to stack')}</span>
          <span className="stat-value">{formatMoney(displayAmount(totals.incomeMinor - totals.expenseMinor).amountMinor, displayCurrency)}</span>
        </div>
      </div>

      <section className="section">
        <div className="section-head"><h2>Last 6 months</h2></div>
        <div className="card" style={{ padding: 16 }}>
          <div style={{ display: 'flex', alignItems: 'flex-end', gap: 8, height: 100 }}>
            {history.map((item) => {
              const height = Math.max(4, ((item.incomeMinor + item.expenseMinor) / maxHistory) * 82);
              return (
                <div key={item.key} style={{ flex: 1, display: 'flex', flexDirection: 'column', justifyContent: 'flex-end', alignItems: 'center', gap: 6, height: '100%' }}>
                  <div style={{ width: '100%', height, borderRadius: 8, background: 'linear-gradient(180deg, var(--primary), var(--primary-deep))', opacity: item.key === month ? 1 : 0.45 }} />
                  <span className="tiny muted">{monthLabel(item.key).split(' ')[0].slice(0, 3)}</span>
                </div>
              );
            })}
          </div>
        </div>
      </section>

      <section className="section">
        <div className="section-head"><h2>Category breakdown</h2></div>
        <div className="card" style={{ padding: 15 }}>
          {breakdown.length === 0 ? (
            <div className="empty" style={{ padding: 10 }}>No spending in this month.</div>
          ) : (
            breakdown.map((row) => {
              const limit = limits.get(row.category.id) ?? 0;
              const percent = limit > 0 ? row.spentMinor / limit : 0;
              return (
                <div key={row.category.id} style={{ padding: '10px 0', borderBottom: '1px solid var(--border)' }}>
                  <div style={{ display: 'flex', alignItems: 'center', gap: 9, marginBottom: 7 }}>
                    <span className="icon-tile" style={{ width: 28, height: 28, flexBasis: 28, fontSize: 14 }}>{categoryEmoji(row.category)}</span>
                    <strong style={{ flex: 1, fontSize: 13 }}>{categoryName(row.category, theme)}</strong>
                    <span className="tiny muted">{limit > 0 ? `${Math.round(percent * 100)}%` : ''}</span>
                    <span className="small" style={{ fontVariantNumeric: 'tabular-nums' }}>{formatMoney(displayAmount(row.spentMinor).amountMinor, displayCurrency)}</span>
                  </div>
                  <Progress value={percent} danger={limit > 0 && row.spentMinor > limit} />
                </div>
              );
            })
          )}
        </div>
      </section>
    </>
  );
}

/* ----------------------------- Goals ----------------------------- */

export function GoalsScreen() {
  const {
    theme,
    goals,
    contributions,
    scopeOwnerIds,
    currentMember,
    addGoal,
    addContribution,
    displayAmount,
    displayCurrency,
  } = useApp();
  const [showAdd, setShowAdd] = useState(false);
  const [contributionGoal, setContributionGoal] = useState<string | null>(null);
  const scoped = goals.filter((goal) => scopeOwnerIds.includes(goal.ownerId));

  return (
    <>
      <div className="section-head" style={{ marginTop: 18 }}>
        <div>
          <div className="eyebrow">DREAM FUNDS</div>
          <h2 style={{ margin: '4px 0 0', fontSize: 24 }}>{copy(theme, 'Dream Funds', 'Stack Season')}</h2>
        </div>
        <button className="icon-button" onClick={() => setShowAdd(true)} aria-label="New goal"><Icon name="plus" size={18} /></button>
      </div>
      <ScopeSwitch />
      <div className="list" style={{ marginTop: 14 }}>
        {scoped.length === 0 ? (
          <div className="card empty">No stacks yet. Start something worth chasing.</div>
        ) : (
          scoped.map((goal) => {
            const saved = contributions.filter((item) => item.goalId === goal.id).reduce((sum, item) => sum + item.amountMinor, 0);
            const progress = goalProgress(goal, saved);
            const status = goalStatus(goal, saved);
            const canContribute = goal.ownerId === currentMember?.id && status !== 'completed';
            return (
              <div className="card" style={{ padding: 15 }} key={goal.id}>
                <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                  <span className="icon-tile" style={{ width: 34, height: 34, flexBasis: 34 }}>{goalEmoji(goal)}</span>
                  <div style={{ flex: 1, minWidth: 0 }}>
                    <strong style={{ display: 'block', fontSize: 14 }}>{goal.name}</strong>
                    <span className="tiny muted">Owner: {goal.ownerId === currentMember?.id ? 'You' : 'Partner'} · {status}</span>
                  </div>
                  <span className="tiny" style={{ color: status === 'overdue' ? 'var(--expense)' : 'var(--muted)' }}>{Math.round(progress * 100)}%</span>
                </div>
                <div style={{ margin: '10px 0' }}><Progress value={progress} /></div>
                <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 11, color: 'var(--muted)' }}>
                  <span>Saved {formatMoney(displayAmount(saved).amountMinor, displayCurrency)}</span>
                  <span>of {formatMoney(displayAmount(goal.targetMinor).amountMinor, displayCurrency)}</span>
                </div>
                {canContribute ? (
                  <button className="secondary-button" style={{ marginTop: 10, padding: '8px 12px', fontSize: 12 }} onClick={() => setContributionGoal(goal.id)}>
                    Add to the stack
                  </button>
                ) : null}
              </div>
            );
          })
        )}
      </div>
      {showAdd ? <AddGoalModal onClose={() => setShowAdd(false)} /> : null}
      {contributionGoal ? (
        <AddContributionModal goalId={contributionGoal} onClose={() => setContributionGoal(null)} onSave={addContribution} />
      ) : null}
    </>
  );
}

function AddGoalModal({ onClose }: { onClose: () => void }) {
  const { addGoal, theme, household } = useApp();
  const baseCurrency = household?.baseCurrency ?? 'CAD';
  const [name, setName] = useState('');
  const [target, setTarget] = useState('');
  const [emoji, setEmoji] = useState('🎯');
  const [targetDate, setTargetDate] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const value = Number.parseFloat(target);
      if (!Number.isFinite(value) || value <= 0) throw new Error('Enter a target greater than zero.');
      await addGoal({ name, targetMinor: Math.round(value * 100), targetDate: targetDate ? fromInput(targetDate) : null, emoji });
      onClose();
    } catch (submitError) {
      setError(submitError instanceof Error ? submitError.message : 'Could not save this goal.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <Modal title={copy(theme, 'New dream fund', 'New stack')} onClose={onClose}>
      <form className="form-grid" onSubmit={submit}>
        <div className="field"><label>Name</label><input value={name} onChange={(event) => setName(event.target.value)} placeholder="Emergency fund" required /></div>
        <div className="field-row">
          <div className="field"><label>Target ({baseCurrency})</label><input type="number" inputMode="decimal" step="0.01" value={target} onChange={(event) => setTarget(event.target.value)} required /></div>
          <div className="field"><label>Emoji</label><input value={emoji} onChange={(event) => setEmoji(event.target.value)} maxLength={4} /></div>
        </div>
        <div className="field"><label>Target date (optional)</label><input type="date" value={targetDate} onChange={(event) => setTargetDate(event.target.value)} /></div>
        {error ? <div className="error-banner">{error}</div> : null}
        <button className="primary-button" type="submit" disabled={busy}>{busy ? <span className="spinner" /> : null}Save goal</button>
      </form>
    </Modal>
  );
}

function AddContributionModal({
  goalId,
  onClose,
  onSave,
}: {
  goalId: string;
  onClose: () => void;
  onSave: (input: { goalId: string; amountMinor: number; date: Date; note?: string }) => Promise<void>;
}) {
  const { household } = useApp();
  const baseCurrency = household?.baseCurrency ?? 'CAD';
  const [amount, setAmount] = useState('');
  const [date, setDate] = useState(dateInput(new Date()));
  const [note, setNote] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const value = Number.parseFloat(amount);
      if (!Number.isFinite(value) || value <= 0) throw new Error('Enter an amount greater than zero.');
      await onSave({ goalId, amountMinor: Math.round(value * 100), date: fromInput(date), note });
      onClose();
    } catch (submitError) {
      setError(submitError instanceof Error ? submitError.message : 'Could not save this contribution.');
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal title="Add to the stack" onClose={onClose}>
      <form className="form-grid" onSubmit={submit}>
        <div className="field"><label>Amount ({baseCurrency})</label><input type="number" inputMode="decimal" step="0.01" value={amount} onChange={(event) => setAmount(event.target.value)} required /></div>
        <div className="field"><label>Date</label><input type="date" value={date} onChange={(event) => setDate(event.target.value)} /></div>
        <div className="field"><label>Note (optional)</label><input value={note} onChange={(event) => setNote(event.target.value)} /></div>
        {error ? <div className="error-banner">{error}</div> : null}
        <button className="primary-button" type="submit" disabled={busy}>{busy ? <span className="spinner" /> : null}Save contribution</button>
      </form>
    </Modal>
  );
}

/* ----------------------------- Loans ----------------------------- */

export function LoansScreen() {
  const {
    theme,
    loans,
    loanPayments,
    accounts,
    scopeOwnerIds,
    currentMember,
    addLoan,
    logLoanPayment,
    displayAmount,
    displayCurrency,
    profileScope,
  } = useApp();
  const [showAdd, setShowAdd] = useState(false);
  const [payingLoan, setPayingLoan] = useState<Loan | null>(null);
  const [targetDate, setTargetDate] = useState(dateInput(addMonths(new Date(), 12)));
  const [planned, setPlanned] = useState('500');
  const scoped = loans.filter((loan) => scopeOwnerIds.includes(loan.ownerId));
  const active = scoped.filter((loan) => loan.status === 'active' && loan.balanceMinor > 0);
  const totalDebt = active.reduce((sum, loan) => sum + loan.balanceMinor, 0);
  const targetMonths = monthsBetween(new Date(), fromInput(targetDate));
  const required = requiredMonthlyForTarget(active, targetMonths);
  const plannedMinor = Math.round((Number.parseFloat(planned) || 0) * 100);
  const projection = loanProjection(active, plannedMinor);

  return (
    <>
      <div className="section-head" style={{ marginTop: 18 }}>
        <div>
          <div className="eyebrow">DEBT</div>
          <h2 style={{ margin: '4px 0 0', fontSize: 24 }}>{copy(theme, 'Damage Control', 'Damage Report')}</h2>
        </div>
        <button className="icon-button" onClick={() => setShowAdd(true)} aria-label="New loan"><Icon name="plus" size={18} /></button>
      </div>
      <ScopeSwitch />
      <div className="card" style={{ padding: 18, marginTop: 14 }}>
        <div className="eyebrow">TOTAL DEBT</div>
        <div style={{ fontSize: 32, fontWeight: 760, letterSpacing: '-0.03em', marginTop: 4 }}>{formatMoney(displayAmount(totalDebt).amountMinor, displayCurrency)}</div>
        <div className="tiny muted" style={{ marginTop: 4 }}>
          {profileScope === 'household' ? 'Household' : profileScope === 'me' ? 'You' : 'Partner'} · {active.length} active loan{active.length === 1 ? '' : 's'}
        </div>
      </div>
      <div className="card" style={{ padding: 15, marginTop: 12 }}>
        <div className="field-row">
          <div className="field"><label>Target payoff</label><input type="date" value={targetDate} onChange={(event) => setTargetDate(event.target.value)} /></div>
          <div className="field"><label>Monthly plan</label><input type="number" inputMode="decimal" step="0.01" value={planned} onChange={(event) => setPlanned(event.target.value)} /></div>
        </div>
        <div style={{ display: 'flex', justifyContent: 'space-between', marginTop: 12, fontSize: 12 }}>
          <span className="muted">Needed for target</span>
          <strong>{formatMoney(displayAmount(required).amountMinor, displayCurrency)}</strong>
        </div>
        <div style={{ display: 'flex', justifyContent: 'space-between', marginTop: 6, fontSize: 12 }}>
          <span className="muted">Projected payoff</span>
          <strong>{active.length === 0 ? '—' : projection.neverPaysOff ? 'Never at this rate' : projection.projectedDate ? projection.projectedDate.toLocaleDateString() : '—'}</strong>
        </div>
        {projection.neverPaysOff && projection.minimumMonthlyContributionMinor ? (
          <div className="tiny" style={{ color: 'var(--expense)', marginTop: 6 }}>
            Increase to at least {formatMoney(displayAmount(projection.minimumMonthlyContributionMinor).amountMinor, displayCurrency)}/month to make progress.
          </div>
        ) : null}
      </div>
      <div className="list" style={{ marginTop: 14 }}>
        {scoped.length === 0 ? <div className="card empty">No debt in this era.</div> : scoped.map((loan) => {
          const canPay = loan.ownerId === currentMember?.id && loan.status === 'active';
          return (
            <div className="card" style={{ padding: 15 }} key={loan.id}>
              <div style={{ display: 'flex', justifyContent: 'space-between', gap: 10 }}>
                <strong style={{ fontSize: 14 }}>{loan.name}</strong>
                <strong style={{ fontSize: 14 }}>{formatMoney(displayAmount(loan.balanceMinor).amountMinor, displayCurrency)}</strong>
              </div>
              <div className="tiny muted" style={{ marginTop: 4 }}>
                {loan.ownerId === currentMember?.id ? 'You' : 'Partner'} · {loan.annualRate ?? 0}% · {loan.status === 'paidOff' ? 'Paid off' : 'Active'}
              </div>
              {canPay ? (
                <button className="secondary-button" style={{ marginTop: 10, padding: '8px 12px', fontSize: 12 }} onClick={() => setPayingLoan(loan)}>
                  Pay it down
                </button>
              ) : null}
            </div>
          );
        })}
      </div>
      {showAdd ? <AddLoanModal onClose={() => setShowAdd(false)} /> : null}
      {payingLoan ? <LoanPaymentModal loan={payingLoan} accounts={accounts} onClose={() => setPayingLoan(null)} onSave={logLoanPayment} /> : null}
    </>
  );
}

function AddLoanModal({ onClose }: { onClose: () => void }) {
  const { addLoan, theme, household } = useApp();
  const baseCurrency = household?.baseCurrency ?? 'CAD';
  const [name, setName] = useState('');
  const [balance, setBalance] = useState('');
  const [rate, setRate] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const value = Number.parseFloat(balance);
      if (!Number.isFinite(value) || value <= 0) throw new Error('Enter a balance greater than zero.');
      await addLoan({ name, balanceMinor: Math.round(value * 100), annualRate: rate ? Number.parseFloat(rate) : undefined });
      onClose();
    } catch (submitError) {
      setError(submitError instanceof Error ? submitError.message : 'Could not save this loan.');
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal title={copy(theme, 'New damage', 'New debt')} onClose={onClose}>
      <form className="form-grid" onSubmit={submit}>
        <div className="field"><label>Loan name</label><input value={name} onChange={(event) => setName(event.target.value)} required /></div>
        <div className="field-row">
          <div className="field"><label>Outstanding balance ({baseCurrency})</label><input type="number" inputMode="decimal" step="0.01" value={balance} onChange={(event) => setBalance(event.target.value)} required /></div>
          <div className="field"><label>Annual rate %</label><input type="number" inputMode="decimal" step="0.01" value={rate} onChange={(event) => setRate(event.target.value)} placeholder="0" /></div>
        </div>
        {error ? <div className="error-banner">{error}</div> : null}
        <button className="primary-button" type="submit" disabled={busy}>{busy ? <span className="spinner" /> : null}Save loan</button>
      </form>
    </Modal>
  );
}

function LoanPaymentModal({
  loan,
  accounts,
  onClose,
  onSave,
}: {
  loan: Loan;
  accounts: ReturnType<typeof useApp>['accounts'];
  onClose: () => void;
  onSave: ReturnType<typeof useApp>['logLoanPayment'];
}) {
  const { household } = useApp();
  const baseCurrency = household?.baseCurrency ?? 'CAD';
  const [amount, setAmount] = useState('');
  const [date, setDate] = useState(dateInput(new Date()));
  const [accountId, setAccountId] = useState(accounts.find((account) => account.id)?.id ?? '');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const value = Number.parseFloat(amount);
      if (!Number.isFinite(value) || value <= 0) throw new Error('Enter an amount greater than zero.');
      await onSave({ loanId: loan.id, amountMinor: Math.round(value * 100), date: fromInput(date), accountId: accountId || undefined });
      onClose();
    } catch (submitError) {
      setError(submitError instanceof Error ? submitError.message : 'Could not log this payment.');
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal title="Pay it down" onClose={onClose}>
      <form className="form-grid" onSubmit={submit}>
        <div className="field"><label>Amount ({baseCurrency})</label><input type="number" inputMode="decimal" step="0.01" value={amount} onChange={(event) => setAmount(event.target.value)} required /></div>
        <div className="field"><label>Date</label><input type="date" value={date} onChange={(event) => setDate(event.target.value)} /></div>
        <div className="field">
          <label>Pay from account (optional)</label>
          <select value={accountId} onChange={(event) => setAccountId(event.target.value)}>
            <option value="">Planning only</option>
            {accounts.map((account) => <option key={account.id} value={account.id}>{account.name} ({account.currency})</option>)}
          </select>
        </div>
        {error ? <div className="error-banner">{error}</div> : null}
        <button className="primary-button" type="submit" disabled={busy}>{busy ? <span className="spinner" /> : null}Log payment</button>
      </form>
    </Modal>
  );
}

/* ----------------------------- Bills ----------------------------- */

export function BillsScreen() {
  const {
    theme,
    bills,
    billPayments,
    categories,
    currentMember,
    addBill,
    payBill,
    deleteBill,
    displayAmount,
    displayCurrency,
  } = useApp();
  const [showAdd, setShowAdd] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const pay = async (bill: Bill) => {
    try {
      await payBill(bill);
    } catch (payError) {
      setError(payError instanceof Error ? payError.message : 'Could not mark this bill paid.');
    }
  };

  return (
    <>
      <div className="section-head" style={{ marginTop: 18 }}>
        <div>
          <div className="eyebrow">SCHEDULE</div>
          <h2 style={{ margin: '4px 0 0', fontSize: 24 }}>Bills</h2>
        </div>
        <button className="icon-button" onClick={() => setShowAdd(true)} aria-label="New bill"><Icon name="plus" size={18} /></button>
      </div>
      {error ? <div className="error-banner">{error}</div> : null}
      <div className="list" style={{ marginTop: 14 }}>
        {bills.length === 0 ? <div className="card empty">No bills yet.</div> : bills.map((bill) => {
          const due = billCurrentDueDate(bill, billPayments, bill.id);
          const status = billStatus(due);
          const canEdit = bill.ownerId === currentMember?.id;
          return (
            <div className="card" style={{ padding: 15 }} key={bill.id}>
              <div style={{ display: 'flex', justifyContent: 'space-between', gap: 10 }}>
                <strong style={{ fontSize: 14 }}>{bill.name}</strong>
                <strong style={{ fontSize: 14 }}>{formatMoney(displayAmount(bill.amountMinor).amountMinor, displayCurrency)}</strong>
              </div>
              <div className="tiny muted" style={{ marginTop: 4 }}>
                Due {due.toLocaleDateString()} · {bill.recurrence} · {status}
              </div>
              <div style={{ display: 'flex', gap: 8, marginTop: 10 }}>
                {canEdit ? (
                  <>
                    <button className="secondary-button" style={{ padding: '8px 12px', fontSize: 12 }} onClick={() => void pay(bill)}>Mark paid</button>
                    <button className="link-button" style={{ color: 'var(--expense)' }} onClick={() => void deleteBill(bill)}>Delete</button>
                  </>
                ) : <span className="tiny muted">Owned by partner</span>}
              </div>
            </div>
          );
        })}
      </div>
      {showAdd ? <AddBillModal onClose={() => setShowAdd(false)} /> : null}
    </>
  );
}

function AddBillModal({ onClose }: { onClose: () => void }) {
  const { addBill, categories, accounts, household } = useApp();
  const baseCurrency = household?.baseCurrency ?? 'CAD';
  const [name, setName] = useState('');
  const [amount, setAmount] = useState('');
  const [dueDate, setDueDate] = useState(dateInput(new Date()));
  const [recurrence, setRecurrence] = useState<BillRecurrence>('monthly');
  const [categoryId, setCategoryId] = useState(categories.find((category) => category.type === 'expense')?.id ?? '');
  const [accountId, setAccountId] = useState(accounts[0]?.id ?? '');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const value = Number.parseFloat(amount);
      if (!Number.isFinite(value) || value <= 0) throw new Error('Enter an amount greater than zero.');
      await addBill({ name, amountMinor: Math.round(value * 100), dueDate: fromInput(dueDate), recurrence, categoryId, accountId, reminderDaysBefore: 1, remindersEnabled: false });
      onClose();
    } catch (submitError) {
      setError(submitError instanceof Error ? submitError.message : 'Could not save this bill.');
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal title="New bill" onClose={onClose}>
      <form className="form-grid" onSubmit={submit}>
        <div className="field"><label>Name</label><input value={name} onChange={(event) => setName(event.target.value)} required /></div>
        <div className="field-row">
          <div className="field"><label>Amount ({baseCurrency})</label><input type="number" inputMode="decimal" step="0.01" value={amount} onChange={(event) => setAmount(event.target.value)} required /></div>
          <div className="field"><label>Due date</label><input type="date" value={dueDate} onChange={(event) => setDueDate(event.target.value)} /></div>
        </div>
        <div className="field">
          <label>Recurrence</label>
          <select value={recurrence} onChange={(event) => setRecurrence(event.target.value as BillRecurrence)}>
            <option value="monthly">Monthly</option>
            <option value="once">One-time</option>
          </select>
        </div>
        <div className="field">
          <label>Category</label>
          <select value={categoryId} onChange={(event) => setCategoryId(event.target.value)}>
            {categories.filter((category) => category.type === 'expense').map((category) => <option key={category.id} value={category.id}>{category.name}</option>)}
          </select>
        </div>
        <div className="field">
          <label>Account</label>
          <select value={accountId} onChange={(event) => setAccountId(event.target.value)}>
            {accounts.map((account) => <option key={account.id} value={account.id}>{account.name}</option>)}
          </select>
        </div>
        {error ? <div className="error-banner">{error}</div> : null}
        <button className="primary-button" type="submit" disabled={busy}>{busy ? <span className="spinner" /> : null}Save bill</button>
      </form>
    </Modal>
  );
}

/* ----------------------------- Receivables ----------------------------- */

export function ReceivablesScreen() {
  const {
    theme,
    receivables,
    receivablePayments,
    accounts,
    currentMember,
    addReceivable,
    recordReceivablePayment,
    deleteReceivable,
    displayAmount,
    displayCurrency,
  } = useApp();
  const [showAdd, setShowAdd] = useState(false);
  const [paying, setPaying] = useState<Receivable | null>(null);
  return (
    <>
      <div className="section-head" style={{ marginTop: 18 }}>
        <div>
          <div className="eyebrow">MONEY BACK</div>
          <h2 style={{ margin: '4px 0 0', fontSize: 24 }}>Collections</h2>
        </div>
        <button className="icon-button" onClick={() => setShowAdd(true)} aria-label="New receivable"><Icon name="plus" size={18} /></button>
      </div>
      <div className="list" style={{ marginTop: 14 }}>
        {receivables.length === 0 ? <div className="card empty">Nobody owes you right now.</div> : receivables.map((receivable) => {
          const outstanding = receivableOutstanding(receivable, receivablePayments);
          const canEdit = receivable.ownerId === currentMember?.id;
          return (
            <div className="card" style={{ padding: 15 }} key={receivable.id}>
              <div style={{ display: 'flex', justifyContent: 'space-between', gap: 10 }}>
                <strong style={{ fontSize: 14 }}>{receivable.name}</strong>
                <strong style={{ fontSize: 14 }}>{formatMoney(displayAmount(outstanding).amountMinor, displayCurrency)}</strong>
              </div>
              <div className="tiny muted" style={{ marginTop: 4 }}>{receivable.status} · {receivable.date.toLocaleDateString()}</div>
              {canEdit ? (
                <div style={{ display: 'flex', gap: 8, marginTop: 10 }}>
                  <button className="secondary-button" style={{ padding: '8px 12px', fontSize: 12 }} onClick={() => setPaying(receivable)} disabled={outstanding <= 0}>
                    Record money back
                  </button>
                  <button className="link-button" style={{ color: 'var(--expense)' }} onClick={() => void deleteReceivable(receivable)}>Delete</button>
                </div>
              ) : null}
            </div>
          );
        })}
      </div>
      {showAdd ? <AddReceivableModal onClose={() => setShowAdd(false)} onSave={addReceivable} accounts={accounts} /> : null}
      {paying ? <ReceivablePaymentModal receivable={paying} accounts={accounts} onClose={() => setPaying(null)} onSave={recordReceivablePayment} /> : null}
    </>
  );
}

function AddReceivableModal({
  onClose,
  onSave,
  accounts,
}: {
  onClose: () => void;
  accounts: ReturnType<typeof useApp>['accounts'];
  onSave: ReturnType<typeof useApp>['addReceivable'];
}) {
  const { household } = useApp();
  const baseCurrency = household?.baseCurrency ?? 'CAD';
  const [name, setName] = useState('');
  const [amount, setAmount] = useState('');
  const [date, setDate] = useState(dateInput(new Date()));
  const [accountId, setAccountId] = useState('');
  const [note, setNote] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const value = Number.parseFloat(amount);
      if (!Number.isFinite(value) || value <= 0) throw new Error('Enter an amount greater than zero.');
      await onSave({ name, amountMinor: Math.round(value * 100), date: fromInput(date), note, accountId: accountId || undefined });
      onClose();
    } catch (submitError) {
      setError(submitError instanceof Error ? submitError.message : 'Could not save this receivable.');
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal title="New receivable" onClose={onClose}>
      <form className="form-grid" onSubmit={submit}>
        <div className="field"><label>Who / what</label><input value={name} onChange={(event) => setName(event.target.value)} placeholder="Alex — concert tickets" required /></div>
        <div className="field-row">
          <div className="field"><label>Amount ({baseCurrency})</label><input type="number" inputMode="decimal" step="0.01" value={amount} onChange={(event) => setAmount(event.target.value)} required /></div>
          <div className="field"><label>Date</label><input type="date" value={date} onChange={(event) => setDate(event.target.value)} /></div>
        </div>
        <div className="field">
          <label>Paid from account (optional)</label>
          <select value={accountId} onChange={(event) => setAccountId(event.target.value)}>
            <option value="">No account</option>
            {accounts.map((account) => <option key={account.id} value={account.id}>{account.name}</option>)}
          </select>
        </div>
        <div className="field"><label>Note (optional)</label><input value={note} onChange={(event) => setNote(event.target.value)} /></div>
        {error ? <div className="error-banner">{error}</div> : null}
        <button className="primary-button" type="submit" disabled={busy}>{busy ? <span className="spinner" /> : null}Save receivable</button>
      </form>
    </Modal>
  );
}

function ReceivablePaymentModal({
  receivable,
  accounts,
  onClose,
  onSave,
}: {
  receivable: Receivable;
  accounts: ReturnType<typeof useApp>['accounts'];
  onClose: () => void;
  onSave: ReturnType<typeof useApp>['recordReceivablePayment'];
}) {
  const { household } = useApp();
  const baseCurrency = household?.baseCurrency ?? 'CAD';
  const [amount, setAmount] = useState('');
  const [date, setDate] = useState(dateInput(new Date()));
  const [accountId, setAccountId] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const value = Number.parseFloat(amount);
      if (!Number.isFinite(value) || value <= 0) throw new Error('Enter an amount greater than zero.');
      await onSave({ receivableId: receivable.id, amountMinor: Math.round(value * 100), date: fromInput(date), accountId: accountId || undefined });
      onClose();
    } catch (submitError) {
      setError(submitError instanceof Error ? submitError.message : 'Could not save this payment.');
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal title="Money back" onClose={onClose}>
      <form className="form-grid" onSubmit={submit}>
        <div className="field"><label>Amount ({baseCurrency})</label><input type="number" inputMode="decimal" step="0.01" value={amount} onChange={(event) => setAmount(event.target.value)} required /></div>
        <div className="field"><label>Date</label><input type="date" value={date} onChange={(event) => setDate(event.target.value)} /></div>
        <div className="field">
          <label>Deposit into account (optional)</label>
          <select value={accountId} onChange={(event) => setAccountId(event.target.value)}>
            <option value="">No account</option>
            {accounts.map((account) => <option key={account.id} value={account.id}>{account.name}</option>)}
          </select>
        </div>
        {error ? <div className="error-banner">{error}</div> : null}
        <button className="primary-button" type="submit" disabled={busy}>{busy ? <span className="spinner" /> : null}Save payment</button>
      </form>
    </Modal>
  );
}

/* ----------------------------- Net worth ----------------------------- */

export function NetWorthScreen() {
  const {
    theme,
    balances,
    loans,
    receivables,
    receivablePayments,
    currentMember,
    displayCurrency,
  } = useApp();
  const [assets, setAssets] = useState<number | null>(null);
  const [note, setNote] = useState('');

  useEffect(() => {
    let cancelled = false;
    const run = async () => {
      let total = 0;
      let complete = true;
      for (const { account, balanceMinor } of balances) {
        if (account.currency === displayCurrency) total += balanceMinor;
        else {
          try {
            total += Math.round(balanceMinor * (await fetchExchangeRate(account.currency, displayCurrency)));
          } catch {
            complete = false;
          }
        }
      }
      if (!cancelled) {
        setAssets(complete ? total : null);
        setNote(complete ? '' : 'Some currencies could not be converted.');
      }
    };
    void run();
    return () => {
      cancelled = true;
    };
  }, [balances, displayCurrency]);

  const liabilities = loans
    .filter((loan) => loan.status === 'active' && loan.balanceMinor > 0)
    .reduce((sum, loan) => sum + loan.balanceMinor, 0);
  const owed = receivables.reduce((sum, receivable) => sum + receivableOutstanding(receivable, receivablePayments), 0);
  const net = (assets ?? 0) + owed - liabilities;

  return (
    <>
      <div className="section-head" style={{ marginTop: 18 }}>
        <div>
          <div className="eyebrow">THE BIG PICTURE</div>
          <h2 style={{ margin: '4px 0 0', fontSize: 24 }}>{copy(theme, 'Glow-Up Meter', 'The Empire')}</h2>
        </div>
      </div>
      <div className="card" style={{ padding: 20, marginTop: 14, background: 'linear-gradient(135deg, var(--primary), var(--primary-deep))', color: theme === 'neonSyndicate' ? '#08080a' : '#fff' }}>
        <div className="eyebrow" style={{ color: theme === 'neonSyndicate' ? 'rgba(0,0,0,.6)' : 'rgba(255,255,255,.72)' }}>NET WORTH</div>
        <div style={{ fontSize: 36, fontWeight: 780, letterSpacing: '-0.04em', marginTop: 4 }}>{formatMoney(net, displayCurrency)}</div>
        <div className="tiny" style={{ opacity: 0.7, marginTop: 4 }}>{currentMember?.displayName ?? 'You'} · all household accounts</div>
      </div>
      {note ? <div className="info-banner">{note}</div> : null}
      <div className="stat-grid" style={{ marginTop: 14 }}>
        <div className="card stat"><span className="stat-label">Assets</span><span className="stat-value income">{assets == null ? '—' : formatMoney(assets, displayCurrency)}</span></div>
        <div className="card stat"><span className="stat-label">Debt</span><span className="stat-value expense">{formatMoney(liabilities, displayCurrency)}</span></div>
        <div className="card stat"><span className="stat-label">Owed to you</span><span className="stat-value">{formatMoney(owed, displayCurrency)}</span></div>
      </div>
      <section className="section">
        <div className="section-head"><h2>How it adds up</h2></div>
        <div className="card" style={{ padding: 15 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', padding: '8px 0' }}><span>Accounts</span><strong>{assets == null ? '—' : formatMoney(assets, displayCurrency)}</strong></div>
          <div style={{ display: 'flex', justifyContent: 'space-between', padding: '8px 0' }}><span>Receivables</span><strong>{formatMoney(owed, displayCurrency)}</strong></div>
          <div style={{ display: 'flex', justifyContent: 'space-between', padding: '8px 0', borderTop: '1px solid var(--border)' }}><span>Loans</span><strong style={{ color: 'var(--expense)' }}>{liabilities > 0 ? '−' : ''}{formatMoney(liabilities, displayCurrency)}</strong></div>
          <div style={{ display: 'flex', justifyContent: 'space-between', padding: '10px 0 0', borderTop: '1px solid var(--border)', fontSize: 15 }}><strong>Net worth</strong><strong>{formatMoney(net, displayCurrency)}</strong></div>
        </div>
      </section>
    </>
  );
}
