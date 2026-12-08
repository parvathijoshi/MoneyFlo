import type {
  Account,
  AccountAdjustment,
  AccountBalance,
  BudgetProgress,
  Category,
  ChatTransactionDraft,
  CurrencyCode,
  EntryType,
  HouseholdBudgetProgress,
  Loan,
  MonthlyBudget,
  Transaction,
  Transfer,
} from './types';

export function minorUnits(value: number): number {
  return Math.round(value * 100);
}

export function decimalFromMinor(minor: number): number {
  return minor / 100;
}

export function convertMinor(amountMinor: number, rate: number): number {
  return Math.round(amountMinor * rate);
}

export function parseRate(value: string | null | undefined): number | null {
  if (!value) return null;
  const parsed = Number.parseFloat(value);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : null;
}

export function formatRate(value: number): string {
  return Number.isFinite(value) ? String(value) : '1';
}

export function formatMoney(minor: number, currency: CurrencyCode): string {
  const locale = currency === 'INR' ? 'en-IN' : 'en-US';
  return new Intl.NumberFormat(locale, {
    style: 'currency',
    currency,
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  }).format(decimalFromMinor(minor));
}

export function formatSignedMoney(minor: number, currency: CurrencyCode): string {
  const formatted = formatMoney(Math.abs(minor), currency);
  if (minor > 0) return `+${formatted}`;
  if (minor < 0) return `−${formatted}`;
  return formatted;
}

export function monthKey(date: Date): string {
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, '0');
  return `${year}-${month}`;
}

export function monthStart(key: string): Date {
  const [year, month] = key.split('-').map(Number);
  return new Date(year, (month || 1) - 1, 1);
}

export function shiftMonth(key: string, delta: number): string {
  const start = monthStart(key);
  start.setMonth(start.getMonth() + delta);
  return monthKey(start);
}

export function monthLabel(key: string): string {
  return monthStart(key).toLocaleDateString('en-US', { month: 'long', year: 'numeric' });
}

export function sameMonth(date: Date, key: string): boolean {
  return monthKey(date) === key;
}

export function daysBetween(a: Date, b: Date): number {
  return Math.round((a.getTime() - b.getTime()) / 86_400_000);
}

export function initials(name: string): string {
  return name.trim().slice(0, 1).toUpperCase() || 'M';
}

function startOfDay(date: Date): number {
  const copy = new Date(date);
  copy.setHours(0, 0, 0, 0);
  return copy.getTime();
}

export function accountBalances(
  accounts: Account[],
  transactions: Transaction[],
  transfers: Transfer[],
  adjustments: AccountAdjustment[]
): AccountBalance[] {
  return accounts.map((account) => {
    let balance = account.openingBalanceMinor + (account.adjustmentMinor ?? 0);
    const openingSource =
      account.openingDate instanceof Date && !Number.isNaN(account.openingDate.getTime())
        ? account.openingDate
        : account.createdAt;
    const openingDay = startOfDay(openingSource);
    for (const tx of transactions) {
      if (tx.accountId !== account.id || tx.date.getTime() < openingDay) continue;
      balance += tx.type === 'income' ? tx.amountMinor : -tx.amountMinor;
    }
    for (const transfer of transfers) {
      if (transfer.date.getTime() < openingDay) continue;
      if (transfer.sourceAccountId === account.id) {
        balance -= transfer.sourceAmountMinor;
      }
      if (transfer.destinationAccountId === account.id) {
        balance += transfer.destinationAmountMinor;
      }
    }
    for (const adjustment of adjustments) {
      if (adjustment.accountId === account.id && adjustment.date.getTime() >= openingDay) {
        balance += adjustment.amountMinor;
      }
    }
    return { account, balanceMinor: balance };
  });
}

export function monthTotals(
  transactions: Transaction[],
  owners: string[],
  month: string
): { incomeMinor: number; expenseMinor: number } {
  const ownerSet = new Set(owners);
  let incomeMinor = 0;
  let expenseMinor = 0;
  for (const tx of transactions) {
    if (!ownerSet.has(tx.ownerId) || monthKey(tx.date) !== month) continue;
    if (tx.type === 'income') incomeMinor += tx.baseAmountMinor;
    else expenseMinor += tx.baseAmountMinor;
  }
  return { incomeMinor, expenseMinor };
}

export function personalBudgetProgress(
  budgets: MonthlyBudget[],
  transactions: Transaction[],
  categories: Category[],
  owners: string[],
  month: string
): BudgetProgress[] {
  const ownerSet = new Set(owners);
  const categoryMap = new Map(categories.map((category) => [category.id, category]));
  return budgets
    .filter((budget) => ownerSet.has(budget.ownerId) && budget.month === month)
    .map((budget) => {
      const spentMinor = transactions
        .filter(
          (tx) =>
            tx.type === 'expense' &&
            tx.ownerId === budget.ownerId &&
            tx.categoryId === budget.categoryId &&
            monthKey(tx.date) === month
        )
        .reduce((sum, tx) => sum + tx.baseAmountMinor, 0);
      return progressFrom(budget, categoryMap.get(budget.categoryId), spentMinor);
    })
    .sort((a, b) => (a.category?.name || '').localeCompare(b.category?.name || ''));
}

export function householdBudgetProgress(
  budgets: MonthlyBudget[],
  transactions: Transaction[],
  categories: Category[],
  month: string
): HouseholdBudgetProgress[] {
  const byCategory = new Map<
    string,
    { limitMinor: number; spentMinor: number; category?: Category }
  >();
  const categoryMap = new Map(categories.map((category) => [category.id, category]));

  for (const budget of budgets.filter((item) => item.month === month)) {
    const current = byCategory.get(budget.categoryId) ?? {
      limitMinor: 0,
      spentMinor: 0,
      category: categoryMap.get(budget.categoryId),
    };
    current.limitMinor += budget.limitMinor;
    byCategory.set(budget.categoryId, current);
  }

  for (const tx of transactions) {
    if (tx.type !== 'expense' || monthKey(tx.date) !== month) continue;
    const current = byCategory.get(tx.categoryId) ?? {
      limitMinor: 0,
      spentMinor: 0,
      category: categoryMap.get(tx.categoryId),
    };
    current.spentMinor += tx.baseAmountMinor;
    byCategory.set(tx.categoryId, current);
  }

  return [...byCategory.entries()]
    .map(([categoryId, value]) => ({
      categoryId,
      categoryName: value.category?.name ?? 'Category',
      limitMinor: value.limitMinor,
      spentMinor: value.spentMinor,
      remainingMinor: Math.max(value.limitMinor - value.spentMinor, 0),
      overspendMinor: Math.max(value.spentMinor - value.limitMinor, 0),
      percentUsed: value.limitMinor > 0 ? value.spentMinor / value.limitMinor : 0,
      isOverBudget: value.limitMinor > 0 && value.spentMinor > value.limitMinor,
    }))
    .sort((a, b) => b.spentMinor - a.spentMinor);
}

function progressFrom(
  budget: MonthlyBudget,
  category: Category | undefined,
  spentMinor: number
): BudgetProgress {
  return {
    budget,
    category,
    spentMinor,
    remainingMinor: Math.max(budget.limitMinor - spentMinor, 0),
    overspendMinor: Math.max(spentMinor - budget.limitMinor, 0),
    percentUsed: budget.limitMinor > 0 ? spentMinor / budget.limitMinor : 0,
    isOverBudget: spentMinor > budget.limitMinor,
  };
}

export function categoryBreakdown(
  transactions: Transaction[],
  categories: Category[],
  owners: string[],
  month: string
): { category: Category; spentMinor: number; limitMinor: number }[] {
  const ownerSet = new Set(owners);
  const totals = new Map<string, number>();
  for (const tx of transactions) {
    if (tx.type !== 'expense' || !ownerSet.has(tx.ownerId) || monthKey(tx.date) !== month) continue;
    totals.set(tx.categoryId, (totals.get(tx.categoryId) ?? 0) + tx.baseAmountMinor);
  }
  return categories
    .filter((category) => category.type === 'expense')
    .map((category) => ({
      category,
      spentMinor: totals.get(category.id) ?? 0,
      limitMinor: 0,
    }))
    .filter((row) => row.spentMinor > 0)
    .sort((a, b) => b.spentMinor - a.spentMinor);
}

export function goalContributed(goalId: string, contributions: { goalId: string; amountMinor: number }[]): number {
  return contributions
    .filter((contribution) => contribution.goalId === goalId)
    .reduce((sum, contribution) => sum + contribution.amountMinor, 0);
}

export function goalProgress(goal: { targetMinor: number }, contributed: number): number {
  if (goal.targetMinor <= 0) return 0;
  return Math.min(1, contributed / goal.targetMinor);
}

export function goalStatus(
  goal: { targetMinor: number; targetDate?: Date | null; status: string },
  contributed: number
): 'active' | 'achieved' | 'overdue' | 'completed' {
  if (goal.status === 'completed') return 'completed';
  if (contributed >= goal.targetMinor) return 'achieved';
  if (goal.targetDate && goal.targetDate.getTime() < Date.now()) return 'overdue';
  return 'active';
}

export function requiredMonthlyPaymentMinor(
  balanceMinor: number,
  annualRate: number,
  months: number
): number {
  if (balanceMinor <= 0 || months <= 0) return 0;
  const principal = decimalFromMinor(balanceMinor);
  const monthlyRate = annualRate / 1200;
  if (monthlyRate === 0) {
    return Math.ceil((principal / months) * 100);
  }
  const growth = Math.pow(1 + monthlyRate, months);
  const denominator = growth - 1;
  if (denominator === 0) return 0;
  return Math.ceil(((principal * monthlyRate * growth) / denominator) * 100);
}

export function requiredMonthlyForTarget(loans: Loan[], targetMonths: number): number {
  return loans
    .filter((loan) => loan.status === 'active' && loan.balanceMinor > 0)
    .reduce(
      (sum, loan) =>
        sum +
        requiredMonthlyPaymentMinor(
          loan.balanceMinor,
          parseRate(loan.annualRate) ?? 0,
          targetMonths
        ),
      0
    );
}

export function loanProjection(
  loans: Loan[],
  monthlyContributionMinor: number,
  startDate = new Date()
): {
  projectedMonths: number | null;
  projectedDate: Date | null;
  neverPaysOff: boolean;
  minimumMonthlyContributionMinor: number | null;
} {
  const activeLoans = loans.filter((loan) => loan.balanceMinor > 0);
  if (activeLoans.length === 0) {
    return {
      projectedMonths: 0,
      projectedDate: startDate,
      neverPaysOff: false,
      minimumMonthlyContributionMinor: 0,
    };
  }
  if (monthlyContributionMinor <= 0) {
    return {
      projectedMonths: null,
      projectedDate: null,
      neverPaysOff: true,
      minimumMonthlyContributionMinor: null,
    };
  }

  const balances = activeLoans.map((loan) => decimalFromMinor(loan.balanceMinor));
  const rates = activeLoans.map((loan) => (parseRate(loan.annualRate) ?? 0) / 1200);
  const order = rates
    .map((rate, index) => ({ rate, index }))
    .sort((a, b) => b.rate - a.rate)
    .map((item) => item.index);

  const payment = decimalFromMinor(monthlyContributionMinor);
  for (let month = 1; month <= 1200; month += 1) {
    let totalInterest = 0;
    for (let index = 0; index < balances.length; index += 1) {
      if (balances[index] <= 0) continue;
      const interest = balances[index] * rates[index];
      totalInterest += interest;
      balances[index] += interest;
    }
    if (balances.reduce((sum, value) => sum + value, 0) <= 0) {
      return {
        projectedMonths: month - 1,
        projectedDate: addMonths(startDate, month - 1),
        neverPaysOff: false,
        minimumMonthlyContributionMinor: 0,
      };
    }
    if (payment <= totalInterest) {
      return {
        projectedMonths: null,
        projectedDate: null,
        neverPaysOff: true,
        minimumMonthlyContributionMinor: Math.ceil(totalInterest * 100) + 1,
      };
    }
    let remaining = payment;
    for (const index of order) {
      if (remaining <= 0) break;
      const amount = Math.min(balances[index], remaining);
      balances[index] -= amount;
      remaining -= amount;
    }
    if (balances.every((value) => value <= 0)) {
      return {
        projectedMonths: month,
        projectedDate: addMonths(startDate, month),
        neverPaysOff: false,
        minimumMonthlyContributionMinor: null,
      };
    }
  }

  return {
    projectedMonths: null,
    projectedDate: null,
    neverPaysOff: true,
    minimumMonthlyContributionMinor: null,
  };
}

export function addMonths(date: Date, months: number): Date {
  const next = new Date(date);
  next.setMonth(next.getMonth() + months);
  return next;
}

export function billPeriodKey(dueDate: Date, recurrence: 'monthly' | 'once'): string {
  if (recurrence === 'once') return monthKey(dueDate) + `-${String(dueDate.getDate()).padStart(2, '0')}`;
  return monthKey(dueDate);
}

export function billCurrentDueDate(
  bill: { dueDate: Date; recurrence: 'monthly' | 'once' },
  payments: { billId: string; periodKey: string; dueDate: Date }[],
  billId: string,
  today = new Date()
): Date {
  if (bill.recurrence === 'once') return bill.dueDate;
  const day = Math.min(bill.dueDate.getDate(), 28);
  const startMonth = new Date(bill.dueDate.getFullYear(), bill.dueDate.getMonth(), 1);
  const currentMonth = new Date(today.getFullYear(), today.getMonth(), 1);
  // Do not surface a due date before the bill's own first due month.
  let cursor = startMonth > currentMonth ? startMonth : currentMonth;
  let candidate = new Date(cursor.getFullYear(), cursor.getMonth(), day);
  // Walk forward past every period already paid, so pre-paying two months
  // advances twice rather than sticking on the second month.
  for (let guard = 0; guard < 24; guard += 1) {
    const paid = payments.some(
      (payment) => payment.billId === billId && payment.periodKey === monthKey(candidate)
    );
    if (!paid) break;
    candidate = new Date(candidate.getFullYear(), candidate.getMonth() + 1, day);
  }
  return candidate;
}

export function billStatus(
  dueDate: Date,
  today = new Date()
): 'paid' | 'overdue' | 'dueSoon' | 'upcoming' {
  const days = Math.ceil((dueDate.getTime() - today.getTime()) / 86_400_000);
  if (days < 0) return 'overdue';
  if (days <= 7) return 'dueSoon';
  return 'upcoming';
}

export function receivableReceived(
  receivableId: string,
  payments: { receivableId: string; amountMinor: number }[]
): number {
  return payments
    .filter((payment) => payment.receivableId === receivableId)
    .reduce((sum, payment) => sum + payment.amountMinor, 0);
}

export function receivableOutstanding(
  receivable: { id: string; amountMinor: number },
  payments: { receivableId: string; amountMinor: number }[]
): number {
  return Math.max(receivable.amountMinor - receivableReceived(receivable.id, payments), 0);
}

/* ----------------------------- Money Chat ----------------------------- */

const moneyWords = [
  'spent',
  'spend',
  'paid',
  'pay',
  'cost',
  'salary',
  'income',
  'earned',
  'earn',
  'total',
  'amount',
  'due',
  'bought',
  'buy',
  'for',
  'received',
  'got',
  'deposit',
];

const incomeWords = [
  'salary',
  'paycheck',
  'pay day',
  'payday',
  'got paid',
  'income',
  'earned',
  'earn',
  'freelance',
  'bonus',
  'refund',
  'deposit',
  'received',
];

const categoryKeywords: [string, string[]][] = [
  ['grocer', ['grocer', 'grocery', 'supermarket', 'costco', 'food']],
  ['rent', ['rent', 'landlord']],
  ['transport', ['transport', 'gas', 'fuel', 'uber', 'taxi', 'transit', 'parking', 'car']],
  ['dining', ['dining', 'dinner', 'lunch', 'coffee', 'restaurant', 'cafe']],
  ['utilities', ['utility', 'hydro', 'electric', 'internet', 'wifi', 'phone bill']],
  ['shopping', ['shopping', 'clothes', 'shoes', 'amazon', 'store']],
  ['salary', ['salary', 'paycheck', 'payday', 'pay day']],
  ['freelance', ['freelance', 'client', 'invoice']],
];

export function chatAmountMinor(text: string): number | null {
  const pattern =
    /(?:CA\$|US\$|CAD|USD|INR|EUR|\$|₹|€)?\s*(\d{1,3}(?:,\d{3})*(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?)/gi;
  const candidates: { minor: number; hasSignal: boolean }[] = [];
  for (const match of text.matchAll(pattern)) {
    const full = match[0];
    const raw = (match[1] ?? '').replace(/,/g, '');
    const value = Number.parseFloat(raw);
    if (!Number.isFinite(value) || value <= 0) continue;
    const index = match.index ?? 0;
    const prefix = text.slice(Math.max(0, index - 20), index).toLowerCase();
    const hasCurrency = /[$₹€]/.test(full) || /(cad|usd|inr|eur)/i.test(full);
    const hasKeyword = moneyWords.some((word) => prefix.includes(word));
    candidates.push({ minor: minorUnits(value), hasSignal: hasCurrency || hasKeyword });
  }
  return candidates.find((candidate) => candidate.hasSignal)?.minor ?? candidates.at(-1)?.minor ?? null;
}

export function isIncomeText(text: string): boolean {
  const lower = text.toLowerCase();
  return incomeWords.some((word) => lower.includes(word));
}

export function chatCategoryForText(
  text: string,
  type: EntryType,
  categories: Category[]
): Category | undefined {
  const available = categories.filter((category) => category.type === type && category.active);
  const lower = text.toLowerCase();
  for (const [needle, words] of categoryKeywords) {
    if (!words.some((word) => lower.includes(word))) continue;
    const match = available.find(
      (category) =>
        category.id.toLowerCase().includes(needle) ||
        category.name.toLowerCase().includes(needle)
    );
    if (match) return match;
  }
  return available[0];
}

export function chatDraftFromText(
  text: string,
  categories: Category[],
  accounts: Account[],
  ownerId: string,
  defaultAccountId?: string | null
): ChatTransactionDraft | null {
  const amountMinor = chatAmountMinor(text);
  if (!amountMinor) return null;
  const type: EntryType = isIncomeText(text) ? 'income' : 'expense';
  const category = chatCategoryForText(text, type, categories);
  if (!category) return null;
  const ownAccounts = accounts.filter((account) => account.ownerId === ownerId);
  const account =
    accounts.find((item) => item.id === defaultAccountId) ??
    ownAccounts[0] ??
    accounts[0];
  return {
    type,
    amountMinor,
    accountId: account?.id ?? '',
    categoryId: category.id,
    date: new Date(),
    description: text.trim().slice(0, 80),
  };
}

export function chatDraftFromReceipt(
  text: string,
  merchant: string | undefined,
  totalMinor: number | null,
  when: Date | null,
  categories: Category[],
  accounts: Account[],
  ownerId: string,
  defaultAccountId?: string | null
): ChatTransactionDraft {
  const amountMinor = totalMinor ?? chatAmountMinor(text) ?? 0;
  const category =
    chatCategoryForText(`${merchant ?? ''}\n${text}`, 'expense', categories) ??
    categories.find((item) => item.type === 'expense' && item.active);
  const ownAccounts = accounts.filter((account) => account.ownerId === ownerId);
  const account =
    accounts.find((item) => item.id === defaultAccountId) ??
    ownAccounts[0] ??
    accounts[0];
  return {
    type: 'expense',
    amountMinor,
    accountId: account?.id ?? '',
    categoryId: category?.id ?? '',
    date: when ?? new Date(),
    description: (merchant || 'Receipt').slice(0, 80),
  };
}

export function parseReceiptText(text: string): {
  merchant?: string;
  totalMinor?: number;
  date?: Date;
} {
  const lines = text
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter(Boolean);
  const merchant = lines.find(
    (line) =>
      line.length >= 3 &&
      /[a-z]/i.test(line) &&
      !/receipt|invoice/i.test(line)
  );
  const totalWords = ['grand total', 'amount due', 'balance due', 'total'];
  let totalMinor: number | undefined;
  for (let index = 0; index < lines.length; index += 1) {
    const lower = lines[index].toLowerCase();
    if (!totalWords.some((word) => lower.includes(word))) continue;
    const sameLine = chatAmountMinor(lines[index]);
    const nextLine = index + 1 < lines.length ? chatAmountMinor(lines[index + 1]) : null;
    totalMinor = sameLine ?? nextLine ?? undefined;
    if (totalMinor) break;
  }
  const dateMatch = text.match(/\b(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})\b/);
  let date: Date | undefined;
  if (dateMatch) {
    const [, day, month, year] = dateMatch;
    const fullYear = year.length === 2 ? `20${year}` : year;
    const parsed = new Date(Number(fullYear), Number(month) - 1, Number(day));
    if (!Number.isNaN(parsed.getTime()) && parsed.getTime() < Date.now() + 86_400_000) {
      date = parsed;
    }
  }
  return { merchant, totalMinor, date };
}
