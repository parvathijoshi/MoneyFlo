import { useMemo, useState } from 'react';
import { Icon, Progress, ScopeSwitch } from '../components';
import { useApp } from '../store';
import { categoryName, categoryEmoji, copy, goalEmoji } from '../theme';
import {
  formatMoney,
  formatSignedMoney,
  goalProgress,
  goalStatus,
  monthKey,
  monthLabel,
} from '../money';
import type { Transaction } from '../types';
import { TransactionModal, TransferModal } from './Forms';

export function DashboardScreen({
  onOpenGoals,
  onOpenAccounts,
  onOpenMoves,
  onOpenChat,
}: {
  onOpenGoals: () => void;
  onOpenAccounts: () => void;
  onOpenMoves: () => void;
  onOpenChat: () => void;
}) {
  const {
    theme: activeTheme,
    profileName,
    currentMember,
    household,
    scopeOwnerIds,
    transactions,
    goals,
    contributions,
    balances,
    displayAmount,
    displayCurrency,
    profileScope,
  } = useApp();
  const [showTransaction, setShowTransaction] = useState(false);
  const [showTransfer, setShowTransfer] = useState(false);

  const month = monthKey(new Date());
  const ownerSet = new Set(scopeOwnerIds);
  const scopedTransactions = useMemo(
    () =>
      transactions
        .filter((transaction) => ownerSet.has(transaction.ownerId))
        .sort((a, b) => b.date.getTime() - a.date.getTime()),
    [transactions, scopeOwnerIds]
  );
  const monthTransactions = scopedTransactions.filter((transaction) => monthKey(transaction.date) === month);
  const income = monthTransactions
    .filter((transaction) => transaction.type === 'income')
    .reduce((sum, transaction) => sum + transaction.baseAmountMinor, 0);
  const expenses = monthTransactions
    .filter((transaction) => transaction.type === 'expense')
    .reduce((sum, transaction) => sum + transaction.baseAmountMinor, 0);
  const leftover = displayAmount(income - expenses);
  const scopedBalances = balances.filter(({ account }) => ownerSet.has(account.ownerId));
  const scopedGoals = goals.filter((goal) => ownerSet.has(goal.ownerId));
  const activeGoals = scopedGoals
    .filter((goal) => goalStatus(goal, contributions.filter((item) => item.goalId === goal.id).reduce((sum, item) => sum + item.amountMinor, 0)) !== 'completed')
    .slice(0, 4);

  const eyebrow = `MONEYFLO · ${monthLabel(month).toUpperCase()}`;
  const greeting = copy(activeTheme, `Hey bestie, ${profileName}`, `What's good, ${profileName}`);
  const baseCurrency = household?.baseCurrency ?? 'CAD';

  return (
    <>
      <div className="hero">
        <div className="hero-inner">
          <div className="hero-top">
            <span className="eyebrow">{eyebrow}</span>
            <span className="hero-avatar">{(profileName || 'M').slice(0, 1).toUpperCase()}</span>
          </div>
          <h1>{greeting}</h1>
          <div className="hero-sub">Household currency: {baseCurrency}</div>
          <div className="hero-bottom">
            <div className="hero-label">{copy(activeTheme, 'Leftover', 'Left to stack')}</div>
            <div className="hero-amount">{formatMoney(leftover.amountMinor, leftover.currency)}</div>
          </div>
        </div>
      </div>

      <ScopeSwitch />

      <div className="stat-grid" style={{ marginTop: 14 }}>
        <div className="card stat">
          <span className="stat-label">{copy(activeTheme, 'Cash in', 'Stacked')}</span>
          <span className="stat-value income">{formatMoney(displayAmount(income).amountMinor, displayCurrency)}</span>
        </div>
        <div className="card stat">
          <span className="stat-label">{copy(activeTheme, 'Spent', 'Burned')}</span>
          <span className="stat-value expense">{formatMoney(displayAmount(expenses).amountMinor, displayCurrency)}</span>
        </div>
        <div className="card stat">
          <span className="stat-label">{copy(activeTheme, 'Leftover', 'Left to stack')}</span>
          <span className="stat-value">{formatMoney(leftover.amountMinor, leftover.currency)}</span>
        </div>
      </div>

      <div className="action-row" style={{ marginTop: 14 }}>
        <button className="action-primary" onClick={() => setShowTransaction(true)}>
          <span className="action-icon">
            <Icon name="plus" size={17} />
          </span>
          {copy(activeTheme, 'Money move', 'Make a move')}
        </button>
        <button className="action-secondary" onClick={() => setShowTransfer(true)}>
          <Icon name="transfer" size={19} />
          {copy(activeTheme, 'Shuffle', 'Move money')}
        </button>
      </div>

      <section className="section">
        <div className="section-head">
          <h2>{copy(activeTheme, 'Big dream funds', 'Stack Season')}</h2>
          <button className="link-button" onClick={onOpenGoals}>
            See all
          </button>
        </div>
        {activeGoals.length === 0 ? (
          <button className="card placeholder-card" onClick={onOpenGoals} style={{ width: '100%', textAlign: 'left' }}>
            <span className="icon-tile symbol">◎</span>
            <span>
              <strong style={{ display: 'block', fontSize: 14 }}>
                {copy(activeTheme, 'Start a dream fund', 'Start a stack')}
              </strong>
              <span className="tiny muted">
                {copy(activeTheme, 'Future you says thank you', 'Future you will respect the move.')}
              </span>
            </span>
          </button>
        ) : (
          <div className="goal-strip">
            {activeGoals.map((goal) => {
              const saved = contributions
                .filter((contribution) => contribution.goalId === goal.id)
                .reduce((sum, contribution) => sum + contribution.amountMinor, 0);
              const progress = goalProgress(goal, saved);
              return (
                <div className="goal-card" key={goal.id}>
                  <div className="goal-head">
                    <span className="icon-tile" style={{ width: 28, height: 28, flexBasis: 28, fontSize: 14 }}>
                      {goalEmoji(goal)}
                    </span>
                    <span style={{ overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>{goal.name}</span>
                  </div>
                  <div className="goal-amount">{formatMoney(displayAmount(saved).amountMinor, displayCurrency)}</div>
                  <div className="goal-target">of {formatMoney(displayAmount(goal.targetMinor).amountMinor, displayCurrency)}</div>
                  <Progress value={progress} />
                </div>
              );
            })}
          </div>
        )}
      </section>

      <section className="section">
        <div className="section-head">
          <h2>{copy(activeTheme, 'Money pots', 'Stashes')}</h2>
          <button className="link-button" onClick={onOpenAccounts}>
            Manage
          </button>
        </div>
        {scopedBalances.length === 0 ? (
          <button className="card placeholder-card" onClick={onOpenAccounts} style={{ width: '100%', textAlign: 'left' }}>
            <span className="icon-tile symbol">
              <Icon name="building" size={17} />
            </span>
            <span>
              <strong style={{ display: 'block', fontSize: 14 }}>
                {copy(activeTheme, 'No money pots yet', 'No stashes yet')}
              </strong>
              <span className="tiny muted">Create one from More → Stashes.</span>
            </span>
          </button>
        ) : (
          <div className="list">
            {scopedBalances.slice(0, 4).map(({ account, balanceMinor }) => (
              <button className="row" key={account.id} onClick={onOpenAccounts} style={{ textAlign: 'left' }}>
                <span className="icon-tile symbol">
                  <Icon name="building" size={17} />
                </span>
                <span className="row-main">
                  <span className="row-title">{account.name}</span>
                  <span className="row-sub">
                    {account.type} · {account.currency}
                  </span>
                </span>
                <span className="row-amount">{formatMoney(balanceMinor, account.currency)}</span>
              </button>
            ))}
          </div>
        )}
      </section>

      <section className="section">
        <div className="section-head">
          <h2>{copy(activeTheme, 'Latest money moves', 'Recent moves')}</h2>
          <button className="link-button" onClick={onOpenMoves}>
            See all
          </button>
        </div>
        {scopedTransactions.length === 0 ? (
          <div className="card empty">
            No moves yet. Add your first one above.
          </div>
        ) : (
          <div className="list">
            {scopedTransactions.slice(0, 5).map((transaction) => (
              <TransactionRow key={transaction.id} transaction={transaction} />
            ))}
          </div>
        )}
      </section>

      <TransactionModal open={showTransaction} onClose={() => setShowTransaction(false)} />
      <TransferModal open={showTransfer} onClose={() => setShowTransfer(false)} />
    </>
  );
}

export function TransactionRow({ transaction }: { transaction: Transaction }) {
  const { accounts, categories, currentMember, deleteTransaction, theme: activeTheme, displayAmount, displayCurrency } = useApp();
  const account = accounts.find((item) => item.id === transaction.accountId);
  const category = categories.find((item) => item.id === transaction.categoryId);
  const signed = transaction.type === 'income' ? transaction.baseAmountMinor : -transaction.baseAmountMinor;
  const shown = displayAmount(signed);
  const canDelete = account?.ownerId === currentMember?.id;

  const remove = async () => {
    if (!window.confirm('Delete this entry? The account balance will be restored.')) return;
    try {
      await deleteTransaction(transaction.id);
    } catch (error) {
      window.alert(error instanceof Error ? error.message : 'Could not delete this entry.');
    }
  };

  return (
    <div className="row">
      <span className="icon-tile">{categoryEmoji(category)}</span>
      <span className="row-main">
        <span className="row-title">{transaction.description}</span>
        <span className="row-sub">
          {categoryName(category, activeTheme)} · {account?.name ?? 'Account'}
        </span>
      </span>
      <span style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
        <span className="row-amount" style={{ color: transaction.type === 'income' ? 'var(--income)' : 'var(--text)' }}>
          {formatSignedMoney(shown.amountMinor, displayCurrency)}
        </span>
        {canDelete ? (
          <button
            className="icon-button ghost"
            style={{ width: 27, height: 27 }}
            onClick={() => void remove()}
            aria-label="Delete entry"
            title="Delete entry"
          >
            <Icon name="trash" size={13} />
          </button>
        ) : null}
      </span>
    </div>
  );
}
