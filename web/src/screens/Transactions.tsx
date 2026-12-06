import { useMemo, useState } from 'react';
import { Icon, ScopeSwitch } from '../components';
import { useApp } from '../store';
import { categoryEmoji, categoryName, copy } from '../theme';
import { formatSignedMoney, monthKey } from '../money';
import type { EntryType, Transaction } from '../types';
import { TransactionModal } from './Forms';

export function TransactionsScreen() {
  const {
    theme,
    transactions,
    transfers,
    accounts,
    categories,
    scopeOwnerIds,
    displayAmount,
    displayCurrency,
    currentMember,
    deleteTransaction,
  } = useApp();
  const [editing, setEditing] = useState<Transaction | null>(null);
  const [showForm, setShowForm] = useState(false);
  const [filterType, setFilterType] = useState<'all' | EntryType>('all');
  const [filterCategory, setFilterCategory] = useState('');
  const [filterAccount, setFilterAccount] = useState('');

  const ownerSet = new Set(scopeOwnerIds);
  const rows = useMemo(
    () =>
      transactions
        .filter((transaction) => ownerSet.has(transaction.ownerId))
        .filter((transaction) => filterType === 'all' || transaction.type === filterType)
        .filter((transaction) => !filterCategory || transaction.categoryId === filterCategory)
        .filter((transaction) => !filterAccount || transaction.accountId === filterAccount)
        .sort((a, b) => b.date.getTime() - a.date.getTime()),
    [transactions, scopeOwnerIds, filterType, filterCategory, filterAccount]
  );

  const deleteRow = async (transaction: Transaction) => {
    if (!window.confirm('Delete this transaction? The balance will be restored.')) return;
    try {
      await deleteTransaction(transaction.id);
    } catch (error) {
      window.alert(error instanceof Error ? error.message : 'Could not delete this transaction.');
    }
  };

  return (
    <>
      <div className="section-head" style={{ marginTop: 18 }}>
        <div>
          <div className="eyebrow">LEDGER</div>
          <h2 style={{ margin: '4px 0 0', fontSize: 24 }}>Transactions</h2>
        </div>
        <button className="icon-button" onClick={() => { setEditing(null); setShowForm(true); }} aria-label="Add transaction">
          <Icon name="plus" size={18} />
        </button>
      </div>
      <ScopeSwitch />

      <div className="chips" style={{ marginTop: 14 }}>
        <button className={`chip ${filterType === 'all' ? 'active' : ''}`} onClick={() => setFilterType('all')}>All</button>
        <button className={`chip ${filterType === 'expense' ? 'active' : ''}`} onClick={() => setFilterType('expense')}>Expenses</button>
        <button className={`chip ${filterType === 'income' ? 'active' : ''}`} onClick={() => setFilterType('income')}>Income</button>
      </div>

      <div className="field-row" style={{ marginTop: 10 }}>
        <select value={filterCategory} onChange={(event) => setFilterCategory(event.target.value)}>
          <option value="">All categories</option>
          {categories.map((category) => (
            <option key={category.id} value={category.id}>{category.name}</option>
          ))}
        </select>
        <select value={filterAccount} onChange={(event) => setFilterAccount(event.target.value)}>
          <option value="">All accounts</option>
          {accounts.map((account) => (
            <option key={account.id} value={account.id}>{account.name}</option>
          ))}
        </select>
      </div>

      <div className="list" style={{ marginTop: 14 }}>
        {rows.length === 0 ? (
          <div className="card empty">No transactions match these filters.</div>
        ) : (
          rows.map((transaction) => {
            const account = accounts.find((item) => item.id === transaction.accountId);
            const category = categories.find((item) => item.id === transaction.categoryId);
            const signed = transaction.type === 'income' ? transaction.baseAmountMinor : -transaction.baseAmountMinor;
            const shown = displayAmount(signed);
            const canEdit = transaction.ownerId === currentMember?.id;
            const canDelete = account?.ownerId === currentMember?.id;
            return (
              <div className="row" key={transaction.id}>
                <span className="icon-tile">{categoryEmoji(category)}</span>
                <span className="row-main">
                  <span className="row-title">{transaction.description}</span>
                  <span className="row-sub">
                    {categoryName(category, theme)} · {account?.name ?? 'Account'} · {monthKey(transaction.date)}
                  </span>
                </span>
                <span style={{ textAlign: 'right' }}>
                  <span className="row-amount" style={{ color: transaction.type === 'income' ? 'var(--income)' : 'var(--text)' }}>
                    {formatSignedMoney(shown.amountMinor, displayCurrency)}
                  </span>
                  {canEdit || canDelete ? (
                    <span style={{ display: 'flex', gap: 8, justifyContent: 'flex-end', marginTop: 6 }}>
                      {canEdit ? (
                        <button
                          className="link-button"
                          onClick={() => { setEditing(transaction); setShowForm(true); }}
                        >
                          Edit
                        </button>
                      ) : null}
                      {canDelete ? (
                        <button className="link-button" style={{ color: 'var(--expense)' }} onClick={() => deleteRow(transaction)}>
                          Delete
                        </button>
                      ) : null}
                    </span>
                  ) : null}
                </span>
              </div>
            );
          })
        )}
      </div>

      {transfers.length > 0 ? (
        <section className="section">
          <div className="section-head"><h2>Transfers</h2></div>
          <div className="list">
            {transfers
              .filter((transfer) => ownerSet.has(transfer.ownerId))
              .slice(0, 12)
              .map((transfer) => (
                <div className="row" key={transfer.id}>
                  <span className="icon-tile symbol"><Icon name="transfer" size={16} /></span>
                  <span className="row-main">
                    <span className="row-title">
                      {accounts.find((account) => account.id === transfer.sourceAccountId)?.name ?? 'Account'} →{' '}
                      {accounts.find((account) => account.id === transfer.destinationAccountId)?.name ?? 'Account'}
                    </span>
                    <span className="row-sub">{monthKey(transfer.date)}</span>
                  </span>
                  <span className="row-amount">{formatSignedMoney(-transfer.sourceAmountMinor, transfer.sourceCurrency)}</span>
                </div>
              ))}
          </div>
        </section>
      ) : null}

      <TransactionModal open={showForm} editing={editing} onClose={() => { setShowForm(false); setEditing(null); }} />
    </>
  );
}
