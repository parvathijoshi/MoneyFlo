import workerUrl from 'pdfjs-dist/build/pdf.worker.min.mjs?url';
import { chatCategoryForText } from './money';
import type { Category, EntryType, Transaction } from './types';

export interface StatementRow {
  id: string;
  date: Date;
  description: string;
  amountMinor: number;
  type: EntryType;
  categoryId: string;
  include: boolean;
  likelyTransfer: boolean;
  possibleDuplicate: boolean;
}

export interface StatementParseResult {
  rows: StatementRow[];
  rawLines: string[];
  warning: string | null;
  statementKind: 'creditCard' | 'bank' | 'unknown';
}

interface TextItemLike {
  str: string;
  width: number;
  transform: number[];
}

interface AmountMatch {
  valueMinor: number;
  negative: boolean;
  index: number;
  length: number;
  marker: 'CR' | 'DR' | null;
}

const MONTHS: Record<string, number> = {
  jan: 1,
  feb: 2,
  mar: 3,
  apr: 4,
  may: 5,
  jun: 6,
  jul: 7,
  aug: 8,
  sep: 9,
  sept: 9,
  oct: 10,
  nov: 11,
  dec: 12,
};

const BOILERPLATE = [
  'opening balance',
  'closing balance',
  'previous balance',
  'new balance',
  'minimum payment',
  'payment due',
  'credit limit',
  'available credit',
  'total balance',
  'statement period',
  'account summary',
  'important information',
  'page ',
  'continued on',
];

const TRANSFER_HINTS = [
  'payment',
  'thank you',
  'autopay',
  'pre-authorized',
  'preauthorized',
  'transfer',
  'online banking',
  'balance protection',
];

function minor(value: string): number {
  return Math.round(Number.parseFloat(value.replace(/[,$\s]/g, '')) * 100);
}

function normalizeLine(value: string): string {
  return value.replace(/\s+/g, ' ').trim();
}

function detectStatementYear(text: string): number {
  const explicit = text.match(
    /(?:statement|period|from|to)[^\n]{0,120}\b(20\d{2})\b/i
  );
  if (explicit) return Number(explicit[1]);
  const years = [...text.matchAll(/\b(20\d{2})\b/g)].map((match) => Number(match[1]));
  if (years.length > 0) return Math.max(...years);
  return new Date().getFullYear();
}

function safeDate(year: number, month: number, day: number, hasYear: boolean, statementYear: number): Date | null {
  if (!Number.isFinite(year) || !Number.isFinite(month) || !Number.isFinite(day)) return null;
  const date = new Date(hasYear ? year : statementYear, month - 1, day);
  if (date.getMonth() !== month - 1 || date.getDate() !== day) return null;
  if (!hasYear && date.getTime() > Date.now() + 1000 * 60 * 60 * 24 * 7) {
    date.setFullYear(date.getFullYear() - 1);
  }
  return date;
}

function parseDatePrefix(line: string): { date: Date; rest: string } | null {
  let match = line.match(/^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})\b/);
  if (match) {
    const date = safeDate(Number(match[1]), Number(match[2]), Number(match[3]), true, Number(match[1]));
    if (date) return { date, rest: line.slice(match[0].length).trim() };
  }

  match = line.match(/^(\d{1,2})[-/.](\d{1,2})(?:[-/.](\d{2,4}))?\b/);
  if (match) {
    let year = match[3] ? Number(match[3]) : new Date().getFullYear();
    if (match[3]?.length === 2) year += year >= 70 ? 1900 : 2000;
    const date = safeDate(year, Number(match[1]), Number(match[2]), Boolean(match[3]), year);
    if (date) return { date, rest: line.slice(match[0].length).trim() };
  }

  match = line.match(/^(jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec)[a-z]*\.?\s+(\d{1,2})(?:,?\s+(\d{4}))?\b/i);
  if (match) {
    const month = MONTHS[match[1].toLowerCase()];
    const year = match[3] ? Number(match[3]) : new Date().getFullYear();
    const date = safeDate(year, month, Number(match[2]), Boolean(match[3]), year);
    if (date) return { date, rest: line.slice(match[0].length).trim() };
  }

  match = line.match(/^(\d{1,2})\s+(jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec)[a-z]*\.?(?:\s+(\d{4}))?\b/i);
  if (match) {
    const month = MONTHS[match[2].toLowerCase()];
    const year = match[3] ? Number(match[3]) : new Date().getFullYear();
    const date = safeDate(year, month, Number(match[1]), Boolean(match[3]), year);
    if (date) return { date, rest: line.slice(match[0].length).trim() };
  }

  return null;
}

function findAmounts(text: string): AmountMatch[] {
  const matches: AmountMatch[] = [];
  const pattern =
    /(?:CA\$|US\$|CAD|USD|INR|EUR|\$|₹|€)?\s*(\(?-?\d{1,3}(?:,\d{3})*\.\d{2}\)?)\s*(CR|DR)?/gi;
  for (const match of text.matchAll(pattern)) {
    const raw = match[1] ?? '';
    const negative = raw.trim().startsWith('(') || raw.trim().startsWith('-');
    const value = Math.abs(minor(raw));
    if (!Number.isFinite(value) || value <= 0) continue;
    matches.push({
      valueMinor: value,
      negative,
      index: match.index ?? 0,
      length: match[0].length,
      marker: (match[2]?.toUpperCase() as 'CR' | 'DR' | undefined) ?? null,
    });
  }
  return matches;
}

function stripAmounts(text: string, amounts: AmountMatch[]): string {
  let result = text;
  for (const amount of [...amounts].sort((a, b) => b.index - a.index)) {
    result = result.slice(0, amount.index) + ' ' + result.slice(amount.index + amount.length);
  }
  return normalizeLine(
    result
      .replace(/\b(?:balance|amount)\b:?/gi, ' ')
      .replace(/\s{2,}/g, ' ')
  );
}

function isBoilerplate(line: string): boolean {
  const lower = line.toLowerCase();
  return BOILERPLATE.some((phrase) => lower.includes(phrase));
}

function statementKind(text: string): 'creditCard' | 'bank' | 'unknown' {
  if (/(credit card|visa|mastercard|american express|amex|card statement)/i.test(text)) return 'creditCard';
  if (/(chequing|checking|savings account|bank statement|account statement|debit)/i.test(text)) return 'bank';
  return 'unknown';
}

function pickAmount(amounts: AmountMatch[], line: string): AmountMatch | null {
  if (amounts.length === 0) return null;
  if (amounts.length === 1) return amounts[0];
  const marked = amounts.find((amount) => amount.marker);
  if (marked) return marked;
  const negative = amounts.find((amount) => amount.negative);
  if (negative) return negative;
  const lower = line.toLowerCase();
  if (lower.includes('balance')) {
    // The running balance is normally the last amount on a bank row.
    return amounts.length >= 3 ? amounts[amounts.length - 2] : amounts[0];
  }
  // Without a labelled balance column, the first amount after the
  // description is the transaction; later amounts are usually balances or
  // summary columns.
  return amounts[0];
}

const statementCategoryRules: [string, string[]][] = [
  ['grocer', ['whole foods', 'loblaws', 'costco', 'safeway', 'sobeys', 'superstore', 'no frills', 'food basics', 'freshco', 'metro', 'grocery', 'supermarket', 'trader joe', 'kroger']],
  ['dining', ['tim hortons', 'starbucks', 'mcdonald', 'restaurant', 'cafe', 'coffee', 'pizza', 'sushi', 'uber eats', 'doordash', 'skipthedishes', 'bakery', 'pub', 'bar ']],
  ['transport', ['uber', 'lyft', 'presto', 'transit', 'petro', 'shell', 'esso', 'gas ', 'fuel', 'parking', 'taxi', 'via rail']],
  ['utilities', ['netflix', 'spotify', 'disney', 'rogers', 'bell ', 'telus', 'hydro', 'enbridge', 'internet', 'phone bill', 'apple.com/bill', 'prime video', 'subscription']],
  ['shopping', ['amazon', 'best buy', 'canadian tire', 'winners', 'marshalls', 'indigo', 'etsy', 'shein', 'zara', 'h&m', 'target', 'walmart', 'store']],
  ['rent', ['rent', 'landlord', 'property']],
];

function categoryFromHistory(
  description: string,
  type: EntryType,
  categories: Category[],
  transactions: Transaction[]
): string | null {
  const normalized = normalizeDescription(description);
  if (!normalized) return null;
  const tokens = normalized.split(' ').filter((token) => token.length >= 5);
  for (const transaction of transactions) {
    if (transaction.type !== type) continue;
    const existing = normalizeDescription(transaction.description);
    if (!existing) continue;
    const matches = existing === normalized ||
      existing.includes(normalized) ||
      normalized.includes(existing) ||
      tokens.some((token) => existing.includes(token));
    if (!matches) continue;
    if (categories.some((category) => category.id === transaction.categoryId && category.type === type && category.active)) {
      return transaction.categoryId;
    }
  }
  return null;
}

function statementCategoryFor(
  description: string,
  type: EntryType,
  categories: Category[],
  transactions: Transaction[]
): string {
  const fromHistory = categoryFromHistory(description, type, categories, transactions);
  if (fromHistory) return fromHistory;
  const lower = description.toLowerCase();
  if (type === 'income') {
    if (/payroll|salary|direct deposit|paycheque|paycheck|wage/.test(lower)) {
      const salary = categories.find(
        (category) => category.type === 'income' && category.active &&
          (category.id.toLowerCase().includes('salary') || category.name.toLowerCase().includes('salary'))
      );
      if (salary) return salary.id;
    }
    if (/freelance|invoice|client/.test(lower)) {
      const freelance = categories.find(
        (category) => category.type === 'income' && category.active &&
          (category.id.toLowerCase().includes('freelance') || category.name.toLowerCase().includes('freelance'))
      );
      if (freelance) return freelance.id;
    }
  } else {
    for (const [needle, words] of statementCategoryRules) {
      if (!words.some((word) => lower.includes(word))) continue;
      const match = categories.find(
        (category) => category.type === type && category.active &&
          (category.id.toLowerCase().includes(needle) || category.name.toLowerCase().includes(needle))
      );
      if (match) return match.id;
    }
  }
  return categoryFor(description, type, categories);
}

function categoryFor(
  description: string,
  type: EntryType,
  categories: Category[]
): string {
  const match = chatCategoryForText(description, type, categories);
  if (match) return match.id;
  return categories.find((category) => category.type === type && category.active)?.id ?? '';
}

function normalizeDescription(description: string): string {
  return description.toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
}

function looksLikeDuplicate(
  row: Pick<StatementRow, 'date' | 'amountMinor' | 'description'>,
  accountId: string,
  transactions: Transaction[]
): boolean {
  const day = row.date.toDateString();
  const description = normalizeDescription(row.description);
  return transactions.some((transaction) => {
    if (transaction.accountId !== accountId || transaction.date.toDateString() !== day) return false;
    if (transaction.amountMinor !== row.amountMinor) return false;
    const existing = normalizeDescription(transaction.description);
    return existing === description || existing.includes(description) || description.includes(existing);
  });
}

function buildRows(
  lines: string[],
  options: { categories: Category[]; transactions: Transaction[]; accountId: string }
): { rows: StatementRow[]; kind: 'creditCard' | 'bank' | 'unknown'; warning: string | null } {
  const text = lines.join('\n');
  const year = detectStatementYear(text);
  const kind = statementKind(text);
  const rows: StatementRow[] = [];
  let pendingDate: Date | null = null;
  let pendingDescription: string[] = [];
  let pendingAmount: AmountMatch | null = null;
  let pendingMarker: 'CR' | 'DR' | null = null;

  const finish = () => {
    if (!pendingDate) return;
    const description = normalizeLine(pendingDescription.join(' '));
    if (!pendingAmount || isBoilerplate(description) || !description) {
      pendingDate = null;
      pendingDescription = [];
      pendingAmount = null;
      pendingMarker = null;
      return;
    }
    const lower = description.toLowerCase();
    const amount = pendingAmount;
    const creditMarker =
      amount.marker === 'CR' ||
      pendingMarker === 'CR' ||
      amount.negative ||
      /\b(credit|deposit|refund|interest paid|payment from|direct deposit|payroll|salary)\b/i.test(lower);
    const debitMarker =
      amount.marker === 'DR' ||
      pendingMarker === 'DR' ||
      /\b(debit|withdrawal|purchase|charge)\b/i.test(lower) && !creditMarker;

    let type: EntryType = creditMarker && !debitMarker ? 'income' : 'expense';
    if (kind === 'creditCard') {
      type = creditMarker ? 'income' : 'expense';
    }
    const transfer =
      (kind === 'creditCard' &&
        TRANSFER_HINTS.some((hint) => lower.includes(hint)) &&
        type === 'income') ||
      /\b(transfer between|online transfer|account transfer)\b/i.test(lower);

    const categoryId = statementCategoryFor(description, type, options.categories, options.transactions);
    rows.push({
      id: crypto.randomUUID(),
      date: pendingDate,
      description: description.slice(0, 140),
      amountMinor: amount.valueMinor,
      type,
      categoryId,
      include: Boolean(categoryId) && !transfer,
      likelyTransfer: transfer,
      possibleDuplicate: looksLikeDuplicate(
        { date: pendingDate, amountMinor: amount.valueMinor, description },
        options.accountId,
        options.transactions
      ),
    });
    if (rows[rows.length - 1].possibleDuplicate) rows[rows.length - 1].include = false;
    pendingDate = null;
    pendingDescription = [];
    pendingAmount = null;
    pendingMarker = null;
  };

  for (const rawLine of lines) {
    const line = normalizeLine(rawLine);
    if (!line) continue;
    if (isBoilerplate(line) && !parseDatePrefix(line)) continue;

    const dated = parseDatePrefix(line);
    if (dated) {
      finish();
      pendingDate = dated.date;
      let rest = dated.rest;
      const amounts = findAmounts(rest);
      if (amounts.length > 0) {
        const amount = pickAmount(amounts, line);
        if (amount) {
          pendingAmount = amount;
          pendingMarker = amount.marker;
        }
        rest = stripAmounts(rest, amounts);
      }
      pendingDescription = rest ? [rest] : [];
      continue;
    }

    if (!pendingDate) continue;
    const amounts = findAmounts(line);
    if (amounts.length > 0 && !pendingAmount) {
      const amount = pickAmount(amounts, line);
      if (amount) {
        pendingAmount = amount;
        pendingMarker = amount.marker;
      }
      const rest = stripAmounts(line, amounts);
      if (rest) pendingDescription.push(rest);
    } else if (!isBoilerplate(line) && pendingDescription.length < 4) {
      pendingDescription.push(line);
    }
  }
  finish();

  const warning =
    rows.length === 0
      ? 'No transaction rows were found. This may be a scanned/image-only PDF; try exporting a text-based PDF or CSV.'
      : kind === 'unknown'
        ? 'Statement type was not detected. Please review each row before importing.'
        : null;

  return { rows, kind, warning };
}


export interface PastedStatementRow {
  date: Date;
  description: string;
  amountMinor: number;
  type: EntryType;
  sourceCategory: string;
}

/** Parse the common Date / Vendor / Amount / Category table format. */
export function parsePastedTransactions(text: string): PastedStatementRow[] {
  const rows: PastedStatementRow[] = [];
  const lines = text.split(/\r?\n/).map((line) => line.trim()).filter(Boolean);
  for (const line of lines) {
    if (/^date\b/i.test(line)) continue;
    if (/date.*(amount|category)/i.test(line) && /\$|amount/i.test(line)) continue;

    let match = line.match(/^(\d{4})-([01]?\d)-([0-3]?\d)\s+(.+?)\s+(-?\$?\d[\d,]*\.\d{2})\s+(.+)$/);
    let date: Date | null = null;
    let description = '';
    let amountText = '';
    let sourceCategory = '';
    if (match) {
      date = safeDate(Number(match[1]), Number(match[2]), Number(match[3]), true, Number(match[1]));
      description = match[4];
      amountText = match[5];
      sourceCategory = match[6];
    } else {
      match = line.match(/^([01]?\d)[-/]([0-3]?\d)[-/](\d{2,4})\s+(.+?)\s+(-?\$?\d[\d,]*\.\d{2})\s+(.+)$/);
      if (!match) continue;
      let year = Number(match[3]);
      if (match[3].length === 2) year += year >= 70 ? 1900 : 2000;
      date = safeDate(year, Number(match[1]), Number(match[2]), true, year);
      description = match[4];
      amountText = match[5];
      sourceCategory = match[6];
    }
    if (!date) continue;
    const negative = amountText.trim().startsWith('-');
    const amountMinor = Math.abs(minor(amountText));
    if (amountMinor <= 0) continue;
    rows.push({
      date,
      description: normalizeLine(description).slice(0, 140),
      amountMinor,
      type: negative ? 'income' : 'expense',
      sourceCategory: normalizeLine(sourceCategory),
    });
  }
  return rows;
}

function groupItemsIntoLines(items: TextItemLike[]): string[] {
  const sorted = items
    .filter((item) => item.str && item.str.trim())
    .map((item) => ({
      text: item.str,
      x: item.transform[4] ?? 0,
      y: item.transform[5] ?? 0,
      width: item.width ?? 0,
    }))
    .sort((a, b) => (Math.abs(a.y - b.y) > 4 ? b.y - a.y : a.x - b.x));

  const lines: { y: number; parts: typeof sorted }[] = [];
  for (const item of sorted) {
    const line = lines.find((candidate) => Math.abs(candidate.y - item.y) <= 4);
    if (line) {
      line.parts.push(item);
    } else {
      lines.push({ y: item.y, parts: [item] });
    }
  }

  return lines
    .sort((a, b) => b.y - a.y)
    .map((line) => {
      const parts = [...line.parts].sort((a, b) => a.x - b.x);
      let result = '';
      let previousEnd: number | null = null;
      for (const part of parts) {
        if (previousEnd != null) {
          const gap = part.x - previousEnd;
          if (gap > 1.5) result += gap > 8 ? '   ' : ' ';
        }
        result += part.text;
        previousEnd = part.x + (part.width || 0);
      }
      return normalizeLine(result);
    })
    .filter(Boolean);
}

export async function parseStatementPdf(
  file: File,
  options: { categories: Category[]; transactions: Transaction[]; accountId: string }
): Promise<StatementParseResult> {
  const pdfjs = await import('pdfjs-dist');
  pdfjs.GlobalWorkerOptions.workerSrc = workerUrl;
  const data = new Uint8Array(await file.arrayBuffer());
  const pdf = await pdfjs.getDocument({ data }).promise;
  const lines: string[] = [];

  for (let pageNumber = 1; pageNumber <= pdf.numPages; pageNumber += 1) {
    const page = await pdf.getPage(pageNumber);
    const content = await page.getTextContent();
    const items = content.items
      .filter((item) => 'str' in item)
      .map((item) => item as unknown as TextItemLike);
    lines.push(...groupItemsIntoLines(items));
  }

  const textLength = lines.join('').length;
  if (textLength < 30) {
    return {
      rows: [],
      rawLines: lines,
      warning:
        'This PDF has little or no selectable text. It looks scanned. Please export a text-based PDF or CSV from your bank.',
      statementKind: 'unknown',
    };
  }

  const { rows, kind, warning } = buildRows(lines, options);
  return { rows, rawLines: lines, warning, statementKind: kind };
}

export function recalculateDuplicates(
  rows: StatementRow[],
  accountId: string,
  transactions: Transaction[]
): StatementRow[] {
  return rows.map((row) => {
    const possibleDuplicate = looksLikeDuplicate(row, accountId, transactions);
    return {
      ...row,
      possibleDuplicate,
      include: possibleDuplicate ? false : row.include,
    };
  });
}
