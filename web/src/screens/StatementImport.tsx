import { useMemo, useRef, useState } from 'react';
import { Icon } from '../components';
import { useApp } from '../store';
import { categoryEmoji, categoryName } from '../theme';
import { formatMoney } from '../money';
import {
  parsePastedTransactions,
  parseStatementPdf,
  recalculateDuplicates,
  type StatementParseResult,
  type StatementRow,
} from '../statementPdf';
import type { Account, Category, EntryType } from '../types';

function dateInput(date: Date): string {
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;
}

function fromInput(value: string): Date {
  const [year, month, day] = value.split('-').map(Number);
  return new Date(year, (month || 1) - 1, day || 1);
}

export function StatementImportScreen() {
  const { theme, accounts, categories, transactions, addCategory, addTransaction } = useApp();
  const [accountId, setAccountId] = useState(accounts[0]?.id ?? '');
  const [mode, setMode] = useState<'pdf' | 'paste'>('pdf');
  const [pasteText, setPasteText] = useState('');
  const [extraCategories, setExtraCategories] = useState<Category[]>([]);
  const [fileName, setFileName] = useState('');
  const [rows, setRows] = useState<StatementRow[]>([]);
  const [rawLines, setRawLines] = useState<string[]>([]);
  const [warning, setWarning] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [parsing, setParsing] = useState(false);
  const [importing, setImporting] = useState(false);
  const [success, setSuccess] = useState<string | null>(null);
  const fileRef = useRef<HTMLInputElement>(null);

  const account = accounts.find((item) => item.id === accountId) ?? null;
  const selected = rows.filter((row) => row.include && row.amountMinor > 0 && row.categoryId);
  const selectedExpenses = selected
    .filter((row) => row.type === 'expense')
    .reduce((sum, row) => sum + row.amountMinor, 0);
  const selectedIncome = selected
    .filter((row) => row.type === 'income')
    .reduce((sum, row) => sum + row.amountMinor, 0);
  const currency = account?.currency ?? 'CAD';

  const allCategories = useMemo(() => {
    const map = new Map<string, Category>();
    for (const category of [...categories, ...extraCategories]) map.set(category.id, category);
    return [...map.values()];
  }, [categories, extraCategories]);
  const expenseCategories = useMemo(
    () => allCategories.filter((category) => category.type === 'expense' && category.active),
    [allCategories]
  );
  const incomeCategories = useMemo(
    () => allCategories.filter((category) => category.type === 'income' && category.active),
    [allCategories]
  );

  const setRow = (id: string, patch: Partial<StatementRow>) => {
    setRows((current) => current.map((row) => (row.id === id ? { ...row, ...patch } : row)));
  };

  const changeType = (row: StatementRow, type: EntryType) => {
    const available = type === 'expense' ? expenseCategories : incomeCategories;
    const categoryId = available.some((category) => category.id === row.categoryId)
      ? row.categoryId
      : available[0]?.id ?? '';
    setRow(row.id, { type, categoryId, include: Boolean(categoryId) && row.include });
  };

  const changeAccount = (nextId: string) => {
    setAccountId(nextId);
    if (rows.length > 0) setRows(recalculateDuplicates(rows, nextId, transactions));
    setSuccess(null);
  };

  const parseFile = async (file: File | undefined) => {
    if (!file) return;
    if (!account) {
      setError('Choose an account before importing a statement.');
      return;
    }
    if (!/\.pdf$/i.test(file.name) && file.type !== 'application/pdf') {
      setError('Choose a PDF statement.');
      return;
    }
    if (file.size > 25 * 1024 * 1024) {
      setError('That PDF is over 25 MB. Try exporting a smaller statement.');
      return;
    }
    setError(null);
    setWarning(null);
    setSuccess(null);
    setParsing(true);
    setFileName(file.name);
    setRows([]);
    setRawLines([]);
    try {
      const result: StatementParseResult = await parseStatementPdf(file, {
        categories,
        transactions,
        accountId,
      });
      setRows(result.rows);
      setRawLines(result.rawLines);
      setWarning(result.warning);
    } catch (parseError) {
      const name = (parseError as { name?: string }).name;
      if (name === 'PasswordException') {
        setError('That PDF is password-protected. Remove the password and try again.');
      } else {
        setError(parseError instanceof Error ? parseError.message : 'Could not read that PDF.');
      }
    } finally {
      setParsing(false);
      if (fileRef.current) fileRef.current.value = '';
    }
  };

  const changeMode = (next: 'pdf' | 'paste') => {
    setMode(next);
    setRows([]);
    setRawLines([]);
    setWarning(null);
    setError(null);
    setSuccess(null);
    setFileName('');
  };

  const parsePaste = async () => {
    if (!account) {
      setError('Choose an account before importing.');
      return;
    }
    const parsed = parsePastedTransactions(pasteText);
    if (parsed.length === 0) {
      setError('No rows found. Use: Date, Store / Vendor, $ Amount, Category.');
      return;
    }
    setError(null);
    setSuccess(null);
    setWarning(null);
    setParsing(true);
    try {
      const categoryMap = new Map<string, Category>();
      const created: Category[] = [];
      for (const category of allCategories) {
        categoryMap.set(`${category.type}:${category.name.trim().toLowerCase()}`, category);
      }
      for (const row of parsed) {
        const sourceName = row.sourceCategory.trim() || 'Miscellaneous';
        const key = `${row.type}:${sourceName.toLowerCase()}`;
        if (categoryMap.has(key)) continue;
        const existing = allCategories.find(
          (category) =>
            category.type === row.type &&
            category.name.trim().toLowerCase() === sourceName.toLowerCase()
        );
        if (existing) {
          categoryMap.set(key, existing);
          continue;
        }
        const createdCategory = await addCategory({ name: sourceName, type: row.type });
        created.push(createdCategory);
        categoryMap.set(key, createdCategory);
      }
      if (created.length > 0) setExtraCategories((current) => [...current, ...created]);
      const mapped: StatementRow[] = parsed.map((row) => {
        const category = categoryMap.get(
          `${row.type}:${(row.sourceCategory.trim() || 'Miscellaneous').toLowerCase()}`
        );
        return {
          id: crypto.randomUUID(),
          date: row.date,
          description: row.description,
          amountMinor: row.amountMinor,
          type: row.type,
          categoryId: category?.id ?? '',
          include: Boolean(category),
          likelyTransfer: false,
          possibleDuplicate: false,
        };
      });
      setRows(recalculateDuplicates(mapped, accountId, transactions));
      setRawLines(pasteText.split(/\r?\n/).filter(Boolean));
      setFileName('Pasted list');
    } catch (parseError) {
      setError(parseError instanceof Error ? parseError.message : 'Could not prepare those rows.');
    } finally {
      setParsing(false);
    }
  };

  const importSelected = async () => {
    if (!account) {
      setError('Choose an account first.');
      return;
    }
    if (selected.length === 0) {
      setError('Select at least one row with a category.');
      return;
    }
    setError(null);
    setSuccess(null);
    setImporting(true);
    let imported = 0;
    const failures: string[] = [];
    const importedIds = new Set<string>();
    for (const row of selected) {
      try {
        await addTransaction({
          type: row.type,
          amountMinor: row.amountMinor,
          date: row.date,
          accountId: account.id,
          categoryId: row.categoryId,
          description: row.description || 'Statement item',
          note: mode === 'paste' ? 'Imported from pasted statement' : 'Imported from PDF statement',
        });
        imported += 1;
        importedIds.add(row.id);
      } catch (importError) {
        failures.push(
          `${row.description || 'Statement item'}: ${importError instanceof Error ? importError.message : 'failed'}`
        );
      }
    }
    setRows((current) => current.filter((row) => !importedIds.has(row.id)));
    setImporting(false);
    if (failures.length > 0) {
      setError(`Imported ${imported}. ${failures.length} failed. ${failures.slice(0, 3).join(' · ')}`);
    }
    if (imported > 0) {
      setSuccess(`Imported ${imported} transaction${imported === 1 ? '' : 's'} into ${account.name}.`);
    }
  };

  return (
    <>
      <div className="section-head" style={{ marginTop: 18 }}>
        <div>
          <div className="eyebrow">STATEMENTS</div>
          <h2 style={{ margin: '4px 0 0', fontSize: 24 }}>Import Transactions</h2>
        </div>
      </div>

      <div className="card" style={{ padding: 15, marginBottom: 14 }}>
        <div className="field">
          <label>Import into account</label>
          <select value={accountId} onChange={(event) => changeAccount(event.target.value)} disabled={parsing}>
            {accounts.length === 0 ? <option value="">Add an account first</option> : null}
            {accounts.map((item: Account) => (
              <option key={item.id} value={item.id}>
                {item.name} ({item.currency})
              </option>
            ))}
          </select>
        </div>
        <div className="tiny muted" style={{ marginTop: 8 }}>
          Amounts are treated as {currency}. PDFs and pasted rows are processed in your browser.
        </div>
      </div>

      <div className="segmented" style={{ marginBottom: 12 }}>
        <button type="button" className={mode === 'pdf' ? 'active' : ''} onClick={() => changeMode('pdf')}>
          PDF file
        </button>
        <button type="button" className={mode === 'paste' ? 'active' : ''} onClick={() => changeMode('paste')}>
          Paste rows
        </button>
      </div>

      {mode === 'paste' ? (
        <div className="card" style={{ padding: 15, marginBottom: 14 }}>
          <div className="field">
            <label>Paste transactions</label>
            <textarea
              rows={7}
              value={pasteText}
              onChange={(event) => setPasteText(event.target.value)}
              placeholder={'Date (MM-DD-YYYY)    Store / Vendor    $ Amount    Category\n10-01-2026    Rent    $475.00    Room Rent'}
              style={{ resize: 'vertical', minHeight: 150 }}
            />
          </div>
          <div className="tiny muted" style={{ marginTop: 8 }}>
            Categories that do not exist yet will be created. A negative amount is imported as income.
          </div>
          <button
            type="button"
            className="secondary-button"
            style={{ marginTop: 12 }}
            onClick={() => void parsePaste()}
            disabled={parsing || !pasteText.trim() || !account}
          >
            {parsing ? <span className="spinner" /> : null}
            Parse rows
          </button>
        </div>
      ) : (
      <div className={`statement-drop ${parsing ? 'busy' : ''}`}>
        <input
          ref={fileRef}
          type="file"
          accept="application/pdf,.pdf"
          hidden
          onChange={(event) => void parseFile(event.target.files?.[0])}
        />
        <button
          type="button"
          className="secondary-button"
          onClick={() => fileRef.current?.click()}
          disabled={parsing || importing}
        >
          {parsing ? <span className="spinner" /> : <Icon name="moves" size={17} />}
          {parsing ? 'Reading statement…' : fileName ? 'Choose another PDF' : 'Choose PDF statement'}
        </button>
        <div className="tiny muted" style={{ marginTop: 10 }}>
          {fileName ? fileName : 'Credit card or debit statement · text-based PDF'}
        </div>
      </div>
      )}

      {error ? <div className="error-banner">{error}</div> : null}
      {warning ? <div className="info-banner">{warning}</div> : null}
      {success ? <div className="info-banner">{success}</div> : null}

      {rows.length > 0 ? (
        <>
          <div className="statement-toolbar">
            <button
              className="link-button"
              onClick={() => setRows((current) => current.map((row) => ({ ...row, include: true })))}
            >
              Select all
            </button>
            <button
              className="link-button"
              onClick={() => setRows((current) => current.map((row) => ({ ...row, include: false })))}
            >
              Clear selection
            </button>
            <span className="tiny muted" style={{ marginLeft: 'auto' }}>
              {rows.length} row{rows.length === 1 ? '' : 's'} found
            </span>
          </div>

          <div className="list">
            {rows.map((row) => {
              const rowCategories = row.type === 'expense' ? expenseCategories : incomeCategories;
              const category = allCategories.find((item: Category) => item.id === row.categoryId);
              return (
                <div className={`card statement-row ${row.include ? '' : 'excluded'}`} key={row.id}>
                  <div className="statement-row-head">
                    <input
                      className="statement-include"
                      type="checkbox"
                      checked={row.include}
                      onChange={(event) => setRow(row.id, { include: event.target.checked })}
                      aria-label="Include this row"
                    />
                    <input
                      className="statement-date"
                      type="date"
                      value={dateInput(row.date)}
                      onChange={(event) => setRow(row.id, { date: fromInput(event.target.value) })}
                    />
                    <input
                      className="statement-amount"
                      type="number"
                      inputMode="decimal"
                      step="0.01"
                      min="0"
                      defaultValue={(row.amountMinor / 100).toFixed(2)}
                      onBlur={(event) => {
                        const value = Number.parseFloat(event.target.value);
                        setRow(row.id, {
                          amountMinor: Number.isFinite(value) && value > 0 ? Math.round(value * 100) : row.amountMinor,
                        });
                      }}
                      aria-label="Amount"
                    />
                    <button
                      className="icon-button ghost"
                      onClick={() => setRows((current) => current.filter((item) => item.id !== row.id))}
                      aria-label="Remove row"
                    >
                      <Icon name="close" size={15} />
                    </button>
                  </div>

                  <input
                    className="statement-description"
                    value={row.description}
                    onChange={(event) => setRow(row.id, { description: event.target.value })}
                    aria-label="Description"
                  />

                  <div className="statement-fields">
                    <div className="field">
                      <label>Type</label>
                      <select value={row.type} onChange={(event) => changeType(row, event.target.value as EntryType)}>
                        <option value="expense">Expense</option>
                        <option value="income">Income</option>
                      </select>
                    </div>
                    <div className="field">
                      <label>Category</label>
                      <select
                        value={row.categoryId}
                        onChange={(event) => setRow(row.id, { categoryId: event.target.value })}
                      >
                        {rowCategories.length === 0 ? <option value="">No category</option> : null}
                        {rowCategories.map((item: Category) => (
                          <option key={item.id} value={item.id}>
                            {categoryEmoji(item)} {categoryName(item, theme)}
                          </option>
                        ))}
                      </select>
                    </div>
                  </div>

                  {row.possibleDuplicate || row.likelyTransfer ? (
                    <div className="statement-badges">
                      {row.possibleDuplicate ? <span className="statement-badge">Possible duplicate · off</span> : null}
                      {row.likelyTransfer ? <span className="statement-badge transfer">Card payment / transfer · off</span> : null}
                    </div>
                  ) : null}
                </div>
              );
            })}
          </div>

          <div className="statement-summary">
            <div>
              <strong>{selected.length} selected</strong>
              <div className="tiny muted">
                Expenses {formatMoney(selectedExpenses, currency)} · Income {formatMoney(selectedIncome, currency)}
              </div>
            </div>
            <button className="primary-button" onClick={() => void importSelected()} disabled={importing || selected.length === 0}>
              {importing ? <span className="spinner" /> : null}
              Import {selected.length || ''}
            </button>
          </div>
        </>
      ) : null}

      {rawLines.length > 0 ? (
        <details className="statement-raw">
          <summary>Show extracted PDF text ({rawLines.length} lines)</summary>
          <pre>{rawLines.join('\n')}</pre>
        </details>
      ) : null}
    </>
  );
}
