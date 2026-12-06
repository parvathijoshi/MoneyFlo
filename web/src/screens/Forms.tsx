import { useEffect, useMemo, useState } from 'react';
import { Field, Modal, Segmented } from '../components';
import { useApp } from '../store';
import type { EntryType, Transaction } from '../types';

function toDateInput(date: Date): string {
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

function fromDateInput(value: string): Date {
  const [year, month, day] = value.split('-').map(Number);
  return new Date(year, (month || 1) - 1, day || 1);
}

export function TransactionModal({
  open,
  onClose,
  editing,
}: {
  open: boolean;
  onClose: () => void;
  editing?: Transaction | null;
}) {
  const { accounts, categories, addTransaction, updateTransaction, household } = useApp();
  const [type, setType] = useState<EntryType>('expense');
  const [amount, setAmount] = useState('');
  const [description, setDescription] = useState('');
  const [note, setNote] = useState('');
  const [date, setDate] = useState(toDateInput(new Date()));
  const [accountId, setAccountId] = useState('');
  const [categoryId, setCategoryId] = useState('');
  const [rate, setRate] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (!open) return;
    setError(null);
    if (editing) {
      setType(editing.type);
      setAmount(String(editing.amountMinor / 100));
      setDescription(editing.description);
      setNote(editing.note ?? '');
      setDate(toDateInput(editing.date));
      setAccountId(editing.accountId);
      setCategoryId(editing.categoryId);
      setRate(editing.lockedRate);
    } else {
      setType('expense');
      setAmount('');
      setDescription('');
      setNote('');
      setDate(toDateInput(new Date()));
      setAccountId(accounts[0]?.id ?? '');
      const firstCategory = categories.find((category) => category.type === 'expense');
      setCategoryId(firstCategory?.id ?? '');
      setRate('');
    }
  }, [open, editing, accounts, categories]);

  const availableCategories = useMemo(
    () => categories.filter((category) => category.type === type && category.active),
    [categories, type]
  );

  useEffect(() => {
    if (!availableCategories.some((category) => category.id === categoryId)) {
      setCategoryId(availableCategories[0]?.id ?? '');
    }
  }, [availableCategories, categoryId]);

  if (!open) return null;

  const account = accounts.find((item) => item.id === accountId);
  const crossCurrency = account && account.currency !== household?.baseCurrency;

  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setError(null);
    setBusy(true);
    try {
      const amountNumber = Number.parseFloat(amount);
      if (!Number.isFinite(amountNumber) || amountNumber <= 0) throw new Error('Enter an amount greater than zero.');
      const payload = {
        type,
        amountMinor: Math.round(amountNumber * 100),
        date: fromDateInput(date),
        accountId,
        categoryId,
        description,
        note,
        rate: rate.trim() ? Number.parseFloat(rate) : undefined,
      };
      if (editing) await updateTransaction(editing.id, payload);
      else await addTransaction(payload);
      onClose();
    } catch (submitError) {
      setError(submitError instanceof Error ? submitError.message : 'Could not save this entry.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <Modal title={editing ? 'Edit transaction' : 'New transaction'} onClose={onClose}>
      <form className="form-grid" onSubmit={submit}>
        <Segmented
          value={type}
          options={[
            { value: 'expense', label: 'Expense' },
            { value: 'income', label: 'Income' },
          ]}
          onChange={setType}
        />
        <Field label="Amount">
          <input
            type="number"
            inputMode="decimal"
            step="0.01"
            value={amount}
            onChange={(event) => setAmount(event.target.value)}
            placeholder="0.00"
            autoFocus
            required
          />
        </Field>
        <Field label="Description">
          <input
            value={description}
            onChange={(event) => setDescription(event.target.value)}
            placeholder="What was it for?"
            required
          />
        </Field>
        <div className="field-row">
          <Field label="Date">
            <input type="date" value={date} onChange={(event) => setDate(event.target.value)} />
          </Field>
          <Field label="Account">
            <select value={accountId} onChange={(event) => setAccountId(event.target.value)}>
              <option value="">Choose</option>
              {accounts.map((item) => (
                <option key={item.id} value={item.id}>
                  {item.name} ({item.currency})
                </option>
              ))}
            </select>
          </Field>
        </div>
        <Field label="Category">
          <select value={categoryId} onChange={(event) => setCategoryId(event.target.value)}>
            <option value="">Choose</option>
            {availableCategories.map((category) => (
              <option key={category.id} value={category.id}>
                {category.emoji ?? '🏷️'} {category.name}
              </option>
            ))}
          </select>
        </Field>
        {crossCurrency ? (
          <Field label={`Rate (${account?.currency} → base)`}>
            <input
              type="number"
              inputMode="decimal"
              step="0.0001"
              value={rate}
              onChange={(event) => setRate(event.target.value)}
              placeholder="Leave blank for the latest rate"
            />
          </Field>
        ) : null}
        <Field label="Note (optional)">
          <input value={note} onChange={(event) => setNote(event.target.value)} placeholder="Anything to remember?" />
        </Field>
        {error ? <div className="error-banner">{error}</div> : null}
        <button className="primary-button" type="submit" disabled={busy}>
          {busy ? <span className="spinner" /> : null}
          Save transaction
        </button>
      </form>
    </Modal>
  );
}

export function TransferModal({ open, onClose }: { open: boolean; onClose: () => void }) {
  const { accounts, addTransfer } = useApp();
  const [sourceAccountId, setSourceAccountId] = useState('');
  const [destinationAccountId, setDestinationAccountId] = useState('');
  const [amount, setAmount] = useState('');
  const [date, setDate] = useState(toDateInput(new Date()));
  const [note, setNote] = useState('');
  const [rate, setRate] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (!open) return;
    setSourceAccountId(accounts[0]?.id ?? '');
    setDestinationAccountId(accounts[1]?.id ?? '');
    setAmount('');
    setDate(toDateInput(new Date()));
    setNote('');
    setRate('');
    setError(null);
  }, [open, accounts]);

  if (!open) return null;

  const source = accounts.find((account) => account.id === sourceAccountId);
  const destination = accounts.find((account) => account.id === destinationAccountId);
  const crossCurrency = source && destination && source.currency !== destination.currency;

  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setError(null);
    setBusy(true);
    try {
      const amountNumber = Number.parseFloat(amount);
      if (!Number.isFinite(amountNumber) || amountNumber <= 0) throw new Error('Enter an amount greater than zero.');
      await addTransfer({
        sourceAccountId,
        destinationAccountId,
        amountMinor: Math.round(amountNumber * 100),
        date: fromDateInput(date),
        note,
        rate: rate.trim() ? Number.parseFloat(rate) : undefined,
      });
      onClose();
    } catch (submitError) {
      setError(submitError instanceof Error ? submitError.message : 'Could not save this transfer.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <Modal title="Transfer" onClose={onClose}>
      <form className="form-grid" onSubmit={submit}>
        <Field label="From">
          <select value={sourceAccountId} onChange={(event) => setSourceAccountId(event.target.value)}>
            <option value="">Choose</option>
            {accounts.map((account) => (
              <option key={account.id} value={account.id}>
                {account.name} ({account.currency})
              </option>
            ))}
          </select>
        </Field>
        <Field label="To">
          <select value={destinationAccountId} onChange={(event) => setDestinationAccountId(event.target.value)}>
            <option value="">Choose</option>
            {accounts.map((account) => (
              <option key={account.id} value={account.id}>
                {account.name} ({account.currency})
              </option>
            ))}
          </select>
        </Field>
        <Field label="Amount">
          <input
            type="number"
            inputMode="decimal"
            step="0.01"
            value={amount}
            onChange={(event) => setAmount(event.target.value)}
            placeholder="0.00"
            required
          />
        </Field>
        <div className="field-row">
          <Field label="Date">
            <input type="date" value={date} onChange={(event) => setDate(event.target.value)} />
          </Field>
          <Field label="Note">
            <input value={note} onChange={(event) => setNote(event.target.value)} placeholder="Optional" />
          </Field>
        </div>
        {crossCurrency ? (
          <Field label={`Rate (${source?.currency} → ${destination?.currency})`}>
            <input
              type="number"
              inputMode="decimal"
              step="0.0001"
              value={rate}
              onChange={(event) => setRate(event.target.value)}
              placeholder="Leave blank for the latest rate"
            />
          </Field>
        ) : null}
        {error ? <div className="error-banner">{error}</div> : null}
        <button className="primary-button" type="submit" disabled={busy}>
          {busy ? <span className="spinner" /> : null}
          Save transfer
        </button>
      </form>
    </Modal>
  );
}
