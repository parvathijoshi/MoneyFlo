export type CurrencyCode = 'INR' | 'CAD' | 'EUR';
export type EntryType = 'income' | 'expense';
export type AccountType = 'checking' | 'savings' | 'cash' | 'creditCard';
export type ProfileScope = 'me' | 'partner' | 'household';
export type ThemeID = 'blush' | 'neonSyndicate';
export type RateSource = 'automatic' | 'manual';
export type GoalStatus = 'active' | 'achieved' | 'overdue' | 'completed';
export type LoanStatus = 'active' | 'paidOff';
export type BillRecurrence = 'monthly' | 'once';
export type ReceivableStatus = 'active' | 'settled';
export type ChatMessageKind = 'text' | 'receipt';
export type ChatActionStatus = 'none' | 'pending' | 'confirmed' | 'dismissed';

export interface HouseholdInvite {
  email: string;
  code: string;
  active: boolean;
  createdBy: string;
  createdAt: Date;
}

export interface Household {
  id: string;
  memberUids: string[];
  baseCurrency: CurrencyCode;
  createdBy: string;
  createdAt: Date;
  invite?: HouseholdInvite | null;
  activityStartedAt?: Date | null;
}

export interface ManualRateOverride {
  rate: string;
  updatedAt: Date;
}

export interface MemberProfile {
  id: string;
  displayName: string;
  avatarColor?: string | null;
  remindersEnabled: boolean;
  manualRateOverrides: Record<string, ManualRateOverride>;
  displayCurrency?: CurrencyCode | null;
  themeID?: string | null;
  createdAt: Date;
}

export interface Account {
  id: string;
  name: string;
  type: AccountType;
  currency: CurrencyCode;
  openingBalanceMinor: number;
  /** Balance date. Transactions before this date are assumed included in the opening balance. */
  openingDate?: Date | null;
  adjustmentMinor?: number | null;
  ownerId: string;
  createdAt: Date;
  updatedAt: Date;
}

export interface Category {
  id: string;
  name: string;
  emoji?: string | null;
  type: EntryType;
  isDefault: boolean;
  ownerId?: string | null;
  active: boolean;
}

export interface Transaction {
  id: string;
  type: EntryType;
  amountMinor: number;
  date: Date;
  accountId: string;
  categoryId: string;
  description: string;
  note?: string | null;
  ownerId: string;
  baseCurrency: CurrencyCode;
  lockedRate: string;
  baseAmountMinor: number;
  rateSource: RateSource;
  rateTimestamp: Date;
  createdAt: Date;
  updatedAt: Date;
}

export interface Transfer {
  id: string;
  sourceAccountId: string;
  destinationAccountId: string;
  sourceAmountMinor: number;
  sourceCurrency: CurrencyCode;
  destinationAmountMinor: number;
  destinationCurrency: CurrencyCode;
  lockedRate: string;
  rateSource: RateSource;
  rateTimestamp: Date;
  date: Date;
  note?: string | null;
  ownerId: string;
  createdAt: Date;
  updatedAt: Date;
}

export interface MonthlyBudget {
  id: string;
  ownerId: string;
  categoryId: string;
  month: string;
  limitMinor: number;
  createdAt: Date;
  updatedAt: Date;
}

export interface SavingsGoal {
  id: string;
  name: string;
  emoji?: string | null;
  targetMinor: number;
  targetDate?: Date | null;
  ownerId: string;
  status: GoalStatus;
  createdAt: Date;
  updatedAt: Date;
}

export interface GoalContribution {
  id: string;
  goalId: string;
  amountMinor: number;
  date: Date;
  note?: string | null;
  ownerId: string;
  createdAt: Date;
}

export interface Loan {
  id: string;
  name: string;
  balanceMinor: number;
  annualRate?: string | null;
  ownerId: string;
  status: LoanStatus;
  createdAt: Date;
  updatedAt: Date;
}

export interface LoanPayment {
  id: string;
  loanId: string;
  amountMinor: number;
  date: Date;
  accountId?: string | null;
  accountAmountMinor?: number | null;
  accountCurrency?: CurrencyCode | null;
  lockedRate?: string | null;
  rateSource?: RateSource | null;
  rateTimestamp?: Date | null;
  adjustmentId?: string | null;
  ownerId: string;
  createdAt: Date;
}

export interface Bill {
  id: string;
  name: string;
  amountMinor: number;
  dueDate: Date;
  recurrence: BillRecurrence;
  categoryId: string;
  accountId: string;
  reminderDaysBefore: number;
  remindersEnabled: boolean;
  ownerId: string;
  createdAt: Date;
  updatedAt: Date;
}

export interface BillPayment {
  id: string;
  billId: string;
  periodKey: string;
  dueDate: Date;
  amountMinor: number;
  paidById: string;
  paidAt: Date;
  transactionId?: string | null;
  ownerId: string;
  createdAt: Date;
}

export interface Receivable {
  id: string;
  name: string;
  amountMinor: number;
  date: Date;
  note?: string | null;
  accountId?: string | null;
  status: ReceivableStatus;
  ownerId: string;
  createdAt: Date;
  updatedAt: Date;
}

export interface ReceivablePayment {
  id: string;
  receivableId: string;
  amountMinor: number;
  date: Date;
  note?: string | null;
  accountId?: string | null;
  ownerId: string;
  createdAt: Date;
}

export interface AccountAdjustment {
  id: string;
  accountId: string;
  amountMinor: number;
  date: Date;
  note?: string | null;
  ownerId: string;
  createdAt: Date;
}

export interface ChatTransactionDraft {
  type: EntryType;
  amountMinor: number;
  accountId: string;
  categoryId: string;
  date: Date;
  description: string;
}

export interface ChatMessage {
  id: string;
  ownerId: string;
  text: string;
  kind: ChatMessageKind;
  receiptFilename?: string | null;
  createdAt: Date;
  draft?: ChatTransactionDraft | null;
  actionStatus: ChatActionStatus;
  transactionId?: string | null;
}

export interface AccountBalance {
  account: Account;
  balanceMinor: number;
}

export interface BudgetProgress {
  budget: MonthlyBudget;
  category?: Category;
  spentMinor: number;
  remainingMinor: number;
  overspendMinor: number;
  percentUsed: number;
  isOverBudget: boolean;
}

export interface HouseholdBudgetProgress {
  categoryId: string;
  categoryName: string;
  limitMinor: number;
  spentMinor: number;
  remainingMinor: number;
  overspendMinor: number;
  percentUsed: number;
  isOverBudget: boolean;
}

export interface DisplayAmount {
  amountMinor: number;
  currency: CurrencyCode;
  converted: boolean;
}

export interface ExchangeRateQuote {
  from: CurrencyCode;
  to: CurrencyCode;
  rate: number;
  source: RateSource;
  effectiveDate?: Date | null;
  fetchedAt: Date;
  stale: boolean;
}
