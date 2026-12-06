import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useRef,
  useState,
  type ReactNode,
} from 'react';
import {
  EmailAuthProvider,
  GoogleAuthProvider,
  createUserWithEmailAndPassword,
  getRedirectResult,
  linkWithCredential,
  onAuthStateChanged,
  signInWithEmailAndPassword,
  signInWithPopup,
  signInWithRedirect,
  signOut as firebaseSignOut,
  updatePassword,
  type User,
} from 'firebase/auth';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  limit,
  onSnapshot,
  orderBy,
  query,
  setDoc,
  Timestamp,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';
import { auth, db } from './firebase';
import { themeBackground } from './theme';
import {
  accountBalances,
  billCurrentDueDate,
  billPeriodKey,
  chatDraftFromReceipt,
  chatDraftFromText,
  convertMinor,
  formatRate,
  goalContributed,
  monthKey,
  parseRate,
  parseReceiptText,
} from './money';
import type {
  Account,
  AccountAdjustment,
  AccountBalance,
  Bill,
  BillPayment,
  Category,
  ChatMessage,
  ChatTransactionDraft,
  CurrencyCode,
  DisplayAmount,
  EntryType,
  GoalContribution,
  Household,
  HouseholdInvite,
  Loan,
  LoanPayment,
  MemberProfile,
  MonthlyBudget,
  ProfileScope,
  Receivable,
  ReceivablePayment,
  SavingsGoal,
  ThemeID,
  Transaction,
  Transfer,
} from './types';
import { putChatImage, deleteChatImage, clearChatImages } from './chatImages';
import { copy } from './theme';

export type Phase = 'loading' | 'signedOut' | 'needsHousehold' | 'ready';
export type SyncState = 'localOnly' | 'synced' | 'pending' | 'offline';

const DEFAULT_CATEGORIES: Omit<Category, 'ownerId'>[] = [
  { id: 'default-groceries', name: 'Groceries', emoji: '🛒', type: 'expense', isDefault: true, active: true },
  { id: 'default-rent', name: 'Rent', emoji: '🏠', type: 'expense', isDefault: true, active: true },
  { id: 'default-transport', name: 'Transport', emoji: '🚗', type: 'expense', isDefault: true, active: true },
  { id: 'default-dining', name: 'Dining', emoji: '🍰', type: 'expense', isDefault: true, active: true },
  { id: 'default-utilities', name: 'Utilities', emoji: '💡', type: 'expense', isDefault: true, active: true },
  { id: 'default-shopping', name: 'Shopping', emoji: '🛍️', type: 'expense', isDefault: true, active: true },
  { id: 'default-salary', name: 'Salary', emoji: '💰', type: 'income', isDefault: true, active: true },
  { id: 'default-freelance', name: 'Freelance', emoji: '💻', type: 'income', isDefault: true, active: true },
];

const dateKeysByCollection: Record<string, string[]> = {
  household: ['createdAt', 'activityStartedAt'],
  members: ['createdAt'],
  accounts: ['createdAt', 'updatedAt'],
  categories: [],
  transactions: ['date', 'rateTimestamp', 'createdAt', 'updatedAt'],
  transfers: ['date', 'rateTimestamp', 'createdAt', 'updatedAt'],
  budgets: ['createdAt', 'updatedAt'],
  savingsGoals: ['targetDate', 'createdAt', 'updatedAt'],
  goalContributions: ['date', 'createdAt'],
  loans: ['createdAt', 'updatedAt'],
  loanPayments: ['date', 'rateTimestamp', 'createdAt'],
  bills: ['dueDate', 'createdAt', 'updatedAt'],
  billPayments: ['dueDate', 'paidAt', 'createdAt'],
  receivables: ['date', 'createdAt', 'updatedAt'],
  receivablePayments: ['date', 'createdAt'],
  accountAdjustments: ['date', 'createdAt'],
};

function asDate(value: unknown): Date {
  if (value instanceof Timestamp) return value.toDate();
  if (value instanceof Date) return value;
  if (value && typeof value === 'object' && 'toDate' in value && typeof (value as { toDate: () => Date }).toDate === 'function') {
    return (value as { toDate: () => Date }).toDate();
  }
  return new Date(0);
}

function normalizeDates<T extends object>(data: T, keys: string[]): T {
  const record = data as Record<string, unknown>;
  for (const key of keys) {
    if (record[key] == null) continue;
    record[key] = asDate(record[key]);
  }
  return data;
}

function toFirestore(value: unknown): unknown {
  if (value instanceof Date) return Timestamp.fromDate(value);
  if (Array.isArray(value)) return value.map(toFirestore);
  if (value && typeof value === 'object') {
    const result: Record<string, unknown> = {};
    for (const [key, item] of Object.entries(value as Record<string, unknown>)) {
      if (item === undefined) continue;
      result[key] = toFirestore(item);
    }
    return result;
  }
  return value;
}

function toDisplayDate(date: Date): Date {
  return date instanceof Date && !Number.isNaN(date.getTime()) ? date : new Date();
}

function rateCacheKey(from: CurrencyCode, to: CurrencyCode): string {
  return `${from}_${to}`;
}

const rateCache = new Map<string, number>();

export async function fetchExchangeRate(from: CurrencyCode, to: CurrencyCode): Promise<number> {
  if (from === to) return 1;
  const key = rateCacheKey(from, to);
  const cached = rateCache.get(key);
  if (cached) return cached;
  const response = await fetch(`https://api.frankfurter.dev/v1/latest?base=${from}&symbols=${to}`);
  if (!response.ok) throw new Error('Exchange rates are unavailable right now.');
  const payload = (await response.json()) as { rates?: Record<string, number> };
  const rate = payload.rates?.[to];
  if (!rate || rate <= 0) throw new Error('No exchange rate is available for this pair.');
  rateCache.set(key, rate);
  return rate;
}

function themeStorageKey(uid: string): string {
  return `moneyflo.theme.${uid}`;
}

function resolveTheme(member: MemberProfile | undefined, uid: string): ThemeID {
  const local = localStorage.getItem(themeStorageKey(uid));
  if (local === 'blush' || local === 'neonSyndicate') return local;
  if (member?.themeID === 'neonSyndicate' || member?.themeID === 'blush') return member.themeID;
  return 'blush';
}

function authErrorMessage(error: unknown): string {
  const code = (error as { code?: string }).code ?? '';
  switch (code) {
    case 'auth/operation-not-allowed':
      return 'Google sign-in is not enabled yet. Enable it in Firebase Console → Authentication → Sign-in method → Google.';
    case 'auth/unauthorized-domain':
      return 'This site is not authorized for Google sign-in. Add its domain in Firebase Authentication → Settings → Authorized domains.';
    case 'auth/account-exists-with-different-credential':
      return 'An account with this email already uses a password. Sign in with email and password instead.';
    case 'auth/popup-closed-by-user':
      return 'Google sign-in was closed before it finished.';
    case 'auth/popup-blocked':
      return 'Your browser blocked the Google sign-in window. Try again, or use email and password.';
    case 'auth/cancelled-popup-request':
      return 'Google sign-in was cancelled.';
    case 'auth/network-request-failed':
      return 'Network error while signing in with Google.';
    default:
      return error instanceof Error ? error.message : 'Could not sign in with Google.';
  }
}

interface AppContextValue {
  user: User | null;
  phase: Phase;
  household: Household | null;
  members: MemberProfile[];
  currentMember: MemberProfile | null;
  partner: MemberProfile | null;
  accounts: Account[];
  categories: Category[];
  transactions: Transaction[];
  transfers: Transfer[];
  budgets: MonthlyBudget[];
  goals: SavingsGoal[];
  contributions: GoalContribution[];
  loans: Loan[];
  loanPayments: LoanPayment[];
  bills: Bill[];
  billPayments: BillPayment[];
  receivables: Receivable[];
  receivablePayments: ReceivablePayment[];
  adjustments: AccountAdjustment[];
  chatMessages: ChatMessage[];
  olderChatMessages: ChatMessage[];
  balances: AccountBalance[];
  profileScope: ProfileScope;
  theme: ThemeID;
  displayCurrency: CurrencyCode;
  syncState: SyncState;
  error: string | null;
  clearError: () => void;
  setProfileScope: (scope: ProfileScope) => void;
  signIn: (email: string, password: string) => Promise<void>;
  signUp: (email: string, password: string) => Promise<void>;
  signInWithGoogle: () => Promise<void>;
  setPassword: (password: string) => Promise<void>;
  signOut: () => Promise<void>;
  createHousehold: (displayName: string, baseCurrency: CurrencyCode, displayCurrency: CurrencyCode, theme: ThemeID) => Promise<void>;
  joinHousehold: (displayName: string, householdID: string, code: string, displayCurrency: CurrencyCode, theme: ThemeID) => Promise<void>;
  createInvite: (email: string) => Promise<HouseholdInvite>;
  setTheme: (theme: ThemeID) => Promise<void>;
  setDisplayCurrency: (currency: CurrencyCode) => Promise<void>;
  toggleReminders: (enabled: boolean) => Promise<void>;
  addAccount: (input: { name: string; type: Account['type']; currency: CurrencyCode; openingBalanceMinor: number }) => Promise<void>;
  updateAccount: (id: string, input: { name: string; type: Account['type']; openingBalanceMinor: number }) => Promise<void>;
  deleteAccount: (id: string) => Promise<void>;
  addCategory: (input: { name: string; type: EntryType; emoji?: string }) => Promise<void>;
  deleteCategory: (id: string) => Promise<void>;
  addTransaction: (input: {
    type: EntryType;
    amountMinor: number;
    date: Date;
    accountId: string;
    categoryId: string;
    description: string;
    note?: string;
    rate?: number;
  }) => Promise<Transaction>;
  updateTransaction: (id: string, input: {
    type: EntryType;
    amountMinor: number;
    date: Date;
    accountId: string;
    categoryId: string;
    description: string;
    note?: string;
    rate?: number;
  }) => Promise<void>;
  deleteTransaction: (id: string) => Promise<void>;
  addTransfer: (input: {
    sourceAccountId: string;
    destinationAccountId: string;
    amountMinor: number;
    date: Date;
    note?: string;
    rate?: number;
  }) => Promise<void>;
  addBudget: (categoryId: string, limitMinor: number, month: string) => Promise<void>;
  addGoal: (input: { name: string; targetMinor: number; targetDate?: Date | null; emoji?: string }) => Promise<void>;
  addContribution: (input: { goalId: string; amountMinor: number; date: Date; note?: string }) => Promise<void>;
  addLoan: (input: { name: string; balanceMinor: number; annualRate?: number }) => Promise<void>;
  updateLoan: (id: string, input: { name: string; balanceMinor: number; annualRate?: number }) => Promise<void>;
  logLoanPayment: (input: { loanId: string; amountMinor: number; date: Date; accountId?: string }) => Promise<void>;
  addBill: (input: {
    name: string;
    amountMinor: number;
    dueDate: Date;
    recurrence: Bill['recurrence'];
    categoryId: string;
    accountId: string;
    reminderDaysBefore: number;
    remindersEnabled: boolean;
  }) => Promise<void>;
  payBill: (bill: Bill) => Promise<void>;
  deleteBill: (bill: Bill) => Promise<void>;
  addReceivable: (input: { name: string; amountMinor: number; date: Date; note?: string; accountId?: string }) => Promise<void>;
  recordReceivablePayment: (input: { receivableId: string; amountMinor: number; date: Date; note?: string; accountId?: string }) => Promise<void>;
  deleteReceivable: (receivable: Receivable) => Promise<void>;
  sendChatMessage: (text: string) => Promise<void>;
  sendChatReceipt: (dataUrl: string) => Promise<void>;
  confirmChatAction: (input: {
    messageId: string;
    type: EntryType;
    amountMinor: number;
    accountId: string;
    categoryId: string;
    date: Date;
    description: string;
  }) => Promise<void>;
  dismissChatAction: (messageId: string) => Promise<void>;
  deleteChatMessage: (id: string) => Promise<void>;
  clearChat: () => Promise<void>;
  loadOlderChatMessages: () => Promise<void>;
  displayAmount: (fromBaseMinor: number) => DisplayAmount;
  allChatMessages: ChatMessage[];
  hasPendingChat: boolean;
  chatDefaultAccountId: string | null;
  profileName: string;
  scopeOwnerIds: string[];
}

const AppContext = createContext<AppContextValue | null>(null);

export function useApp(): AppContextValue {
  const value = useContext(AppContext);
  if (!value) throw new Error('useApp must be used inside AppProvider');
  return value;
}

export function AppProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [phase, setPhase] = useState<Phase>('loading');
  const [household, setHousehold] = useState<Household | null>(null);
  const [members, setMembers] = useState<MemberProfile[]>([]);
  const [accounts, setAccounts] = useState<Account[]>([]);
  const [categories, setCategories] = useState<Category[]>([]);
  const [transactions, setTransactions] = useState<Transaction[]>([]);
  const [transfers, setTransfers] = useState<Transfer[]>([]);
  const [budgets, setBudgets] = useState<MonthlyBudget[]>([]);
  const [goals, setGoals] = useState<SavingsGoal[]>([]);
  const [contributions, setContributions] = useState<GoalContribution[]>([]);
  const [loans, setLoans] = useState<Loan[]>([]);
  const [loanPayments, setLoanPayments] = useState<LoanPayment[]>([]);
  const [bills, setBills] = useState<Bill[]>([]);
  const [billPayments, setBillPayments] = useState<BillPayment[]>([]);
  const [receivables, setReceivables] = useState<Receivable[]>([]);
  const [receivablePayments, setReceivablePayments] = useState<ReceivablePayment[]>([]);
  const [adjustments, setAdjustments] = useState<AccountAdjustment[]>([]);
  const [chatMessages, setChatMessages] = useState<ChatMessage[]>([]);
  const [olderChatMessages, setOlderChatMessages] = useState<ChatMessage[]>([]);
  const [profileScope, setProfileScopeState] = useState<ProfileScope>('me');
  const [theme, setThemeState] = useState<ThemeID>('blush');
  const [syncState, setSyncState] = useState<SyncState>('localOnly');
  const [error, setError] = useState<string | null>(null);
  const [baseToDisplayRate, setBaseToDisplayRate] = useState<number>(1);
  const listenersRef = useRef<Array<() => void>>([]);
  const householdIDRef = useRef<string | null>(null);
  const userRef = useRef<User | null>(null);

  const clearError = useCallback(() => setError(null), []);

  const detach = useCallback(() => {
    listenersRef.current.forEach((unsubscribe) => unsubscribe());
    listenersRef.current = [];
  }, []);

  const resetData = useCallback(() => {
    setHousehold(null);
    setMembers([]);
    setAccounts([]);
    setCategories([]);
    setTransactions([]);
    setTransfers([]);
    setBudgets([]);
    setGoals([]);
    setContributions([]);
    setLoans([]);
    setLoanPayments([]);
    setBills([]);
    setBillPayments([]);
    setReceivables([]);
    setReceivablePayments([]);
    setAdjustments([]);
    setChatMessages([]);
    setOlderChatMessages([]);
    setSyncState('localOnly');
  }, []);

  const currentMember = useMemo(
    () => members.find((member) => member.id === user?.uid) ?? null,
    [members, user?.uid]
  );
  const partner = useMemo(
    () => members.find((member) => member.id !== user?.uid) ?? null,
    [members, user?.uid]
  );

  useEffect(() => {
    userRef.current = user;
  }, [user]);

  // Resolve the theme from the device override, then the member profile.
  useEffect(() => {
    if (!user) {
      setThemeState('blush');
      return;
    }
    setThemeState(resolveTheme(currentMember ?? undefined, user.uid));
  }, [user, currentMember]);

  useEffect(() => {
    document.documentElement.dataset.theme = theme;
    document.documentElement.style.setProperty('--hero-image', `url('${themeBackground(theme)}')`);
    const color = theme === 'neonSyndicate' ? '#08080A' : '#FDEBF3';
    document.querySelector('meta[name="theme-color"]')?.setAttribute('content', color);
  }, [theme]);

  // Display conversion base -> member display currency.
  useEffect(() => {
    let cancelled = false;
    const display = currentMember?.displayCurrency ?? household?.baseCurrency ?? 'CAD';
    const base = household?.baseCurrency ?? 'CAD';
    if (display === base) {
      setBaseToDisplayRate(1);
      return;
    }
    fetchExchangeRate(base, display)
      .then((rate) => {
        if (!cancelled) setBaseToDisplayRate(rate);
      })
      .catch(() => {
        if (!cancelled) setBaseToDisplayRate(1);
      });
    return () => {
      cancelled = true;
    };
  }, [currentMember?.displayCurrency, household?.baseCurrency]);

  const attachHousehold = useCallback(
    (householdID: string) => {
      detach();
      const basePath = `households/${householdID}`;
      const subscribeDoc = <T extends object>(
        path: string,
        key: string,
        setter: (value: T | null) => void,
        keys: string[]
      ) => {
        const unsubscribe = onSnapshot(
          doc(db, path),
          (snapshot) => {
            setter(snapshot.exists() ? normalizeDates({ ...(snapshot.data() as T), id: snapshot.id }, keys) : null);
            setSyncState(navigator.onLine ? 'synced' : 'offline');
          },
          (snapshotError) => {
            console.error('[moneyflo] document listener failed', path, snapshotError);
            setError(`${path}: ${snapshotError.message}`);
            setSyncState('offline');
          }
        );
        listenersRef.current.push(unsubscribe);
      };

      const subscribeCollection = <T extends object>(
        name: string,
        setter: (value: T[]) => void
      ) => {
        const unsubscribe = onSnapshot(
          collection(db, `${basePath}/${name}`),
          (snapshot) => {
            const rows = snapshot.docs.map((item) =>
              normalizeDates({ ...(item.data() as T), id: item.id }, dateKeysByCollection[name] ?? [])
            );
            setter(rows);
            setSyncState(navigator.onLine ? 'synced' : 'offline');
          },
          (snapshotError) => {
            console.error('[moneyflo] collection listener failed', name, snapshotError);
            setError(`${name}: ${snapshotError.message}`);
            setSyncState('offline');
          }
        );
        listenersRef.current.push(unsubscribe);
      };

      subscribeDoc<Household>(basePath, 'household', setHousehold, dateKeysByCollection.household);
      subscribeCollection<MemberProfile>('members', setMembers);
      subscribeCollection<Account>('accounts', setAccounts);
      subscribeCollection<Category>('categories', setCategories);
      subscribeCollection<Transaction>('transactions', setTransactions);
      subscribeCollection<Transfer>('transfers', setTransfers);
      subscribeCollection<MonthlyBudget>('budgets', setBudgets);
      subscribeCollection<SavingsGoal>('savingsGoals', setGoals);
      subscribeCollection<GoalContribution>('goalContributions', setContributions);
      subscribeCollection<Loan>('loans', setLoans);
      subscribeCollection<LoanPayment>('loanPayments', setLoanPayments);
      subscribeCollection<Bill>('bills', setBills);
      subscribeCollection<BillPayment>('billPayments', setBillPayments);
      subscribeCollection<Receivable>('receivables', setReceivables);
      subscribeCollection<ReceivablePayment>('receivablePayments', setReceivablePayments);
      subscribeCollection<AccountAdjustment>('accountAdjustments', setAdjustments);

      const uid = userRef.current?.uid;
      if (uid) {
        const chatUnsubscribe = onSnapshot(
          query(
            collection(db, `${basePath}/memberChats/${uid}/messages`),
            orderBy('createdAt', 'desc'),
            limit(50)
          ),
          (snapshot) => {
            const rows = snapshot.docs.map((item) => {
              const data = normalizeDates(
                { ...(item.data() as Record<string, unknown>), id: item.id },
                ['createdAt']
              ) as unknown as ChatMessage;
              if (data.draft) {
                data.draft = {
                  ...data.draft,
                  date: asDate((data.draft as unknown as Record<string, unknown>).date),
                };
              }
              return data;
            });
            setChatMessages(rows);
          },
          (snapshotError) => {
            console.error('[moneyflo] chat listener failed', snapshotError);
            setError(`chat: ${snapshotError.message}`);
          }
        );
        listenersRef.current.push(chatUnsubscribe);
      }
    },
    [detach]
  );

  const resolveHousehold = useCallback(
    async (signedInUser: User) => {
      setPhase('loading');
      setSyncState('localOnly');
      try {
        const userDoc = await getDoc(doc(db, 'users', signedInUser.uid));
        const householdID = userDoc.exists() ? (userDoc.data().householdID as string | undefined) : undefined;
        if (!householdID) {
          setPhase('needsHousehold');
          return;
        }
        householdIDRef.current = householdID;
        const householdDoc = await getDoc(doc(db, 'households', householdID));
        if (!householdDoc.exists()) {
          setPhase('needsHousehold');
          return;
        }
        attachHousehold(householdID);
        setPhase('ready');
      } catch (loadError) {
        setError(loadError instanceof Error ? loadError.message : 'Could not load your household.');
        setPhase('needsHousehold');
      }
    },
    [attachHousehold]
  );

  useEffect(() => {
    const unsubscribe = onAuthStateChanged(auth, (nextUser) => {
      setUser(nextUser);
      if (!nextUser) {
        detach();
        resetData();
        setPhase('signedOut');
        return;
      }
      void resolveHousehold(nextUser);
    });
    return () => {
      unsubscribe();
      detach();
    };
  }, [detach, resetData, resolveHousehold]);

  const signIn = useCallback(async (email: string, password: string) => {
    await signInWithEmailAndPassword(auth, email, password);
  }, []);

  const signUp = useCallback(async (email: string, password: string) => {
    await createUserWithEmailAndPassword(auth, email, password);
  }, []);

  const signInWithGoogle = useCallback(async () => {
    const ua = navigator.userAgent;
    const iosStandalone =
      (/iPhone|iPad|iPod/.test(ua) ||
      (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1)) &&
      (window.matchMedia('(display-mode: standalone)').matches ||
        (navigator as Navigator & { standalone?: boolean }).standalone === true);
    if (iosStandalone) {
      throw new Error(
        'Google sign-in cannot return to the iPhone Home Screen app. Open the site in Safari to sign in with Google and set a password, then use email and password here.'
      );
    }
    const provider = new GoogleAuthProvider();
    provider.setCustomParameters({ prompt: 'select_account' });
    try {
      // Popup keeps the auth result on this page and avoids the redirect-state
      // loss that Safari and iOS storage partitioning can cause.
      await signInWithPopup(auth, provider);
    } catch (error) {
      const code = (error as { code?: string }).code;
      if (code === 'auth/popup-blocked' || code === 'auth/operation-not-supported-in-this-environment') {
        await signInWithRedirect(auth, provider);
        return;
      }
      throw new Error(authErrorMessage(error));
    }
  }, []);

  const setPassword = useCallback(async (password: string) => {
    const current = auth.currentUser;
    if (!current?.email) throw new Error('Sign in with an email address first.');
    if (password.length < 6) throw new Error('Use at least 6 characters.');
    const hasPassword = current.providerData.some((provider) => provider.providerId === 'password');
    try {
      if (hasPassword) {
        await updatePassword(current, password);
      } else {
        await linkWithCredential(current, EmailAuthProvider.credential(current.email, password));
      }
    } catch (error) {
      const code = (error as { code?: string }).code;
      if (code === 'auth/requires-recent-login') {
        throw new Error('Please sign out and sign in again, then try setting your password.');
      }
      throw new Error(authErrorMessage(error));
    }
  }, []);

  useEffect(() => {
    // Surfaces errors from the mobile Google redirect flow.
    getRedirectResult(auth).catch((error) => setError(authErrorMessage(error)));
  }, []);

  const signOut = useCallback(async () => {
    await firebaseSignOut(auth);
    localStorage.removeItem('moneyflo.theme.' + (userRef.current?.uid ?? ''));
  }, []);

  const createHousehold = useCallback(
    async (
      displayName: string,
      baseCurrency: CurrencyCode,
      displayCurrency: CurrencyCode,
      chosenTheme: ThemeID
    ) => {
      const signedInUser = userRef.current;
      if (!signedInUser) throw new Error('Sign in first.');
      const householdID = crypto.randomUUID();
      const now = new Date();
      const household: Household = {
        id: householdID,
        memberUids: [signedInUser.uid],
        baseCurrency,
        createdBy: signedInUser.uid,
        createdAt: now,
        invite: null,
        activityStartedAt: null,
      };
      await setDoc(doc(db, 'households', householdID), toFirestore(household) as Record<string, unknown>);
      const member: MemberProfile = {
        id: signedInUser.uid,
        displayName: displayName.trim() || 'Me',
        avatarColor: null,
        remindersEnabled: true,
        manualRateOverrides: {},
        displayCurrency,
        themeID: chosenTheme,
        createdAt: now,
      };
      await setDoc(
        doc(db, 'households', householdID, 'members', signedInUser.uid),
        toFirestore(member) as Record<string, unknown>
      );
      const batch = writeBatch(db);
      for (const category of DEFAULT_CATEGORIES) {
        batch.set(doc(db, 'households', householdID, 'categories', category.id), {
          ...category,
          ownerId: null,
        });
      }
      await batch.commit();
      await setDoc(doc(db, 'users', signedInUser.uid), { householdID });
      localStorage.setItem(themeStorageKey(signedInUser.uid), chosenTheme);
      householdIDRef.current = householdID;
      attachHousehold(householdID);
      setPhase('ready');
    },
    [attachHousehold]
  );

  const joinHousehold = useCallback(
    async (
      displayName: string,
      householdIDInput: string,
      code: string,
      displayCurrency: CurrencyCode,
      chosenTheme: ThemeID
    ) => {
      const signedInUser = userRef.current;
      if (!signedInUser) throw new Error('Sign in first.');
      const householdID = householdIDInput.trim();
      if (!householdID) throw new Error('Enter the household ID.');
      const householdRef = doc(db, 'households', householdID);
      const householdSnapshot = await getDoc(householdRef);
      if (!householdSnapshot.exists()) throw new Error('This household could not be found.');
      const existing = householdSnapshot.data() as unknown as Household;
      if (existing.memberUids.includes(signedInUser.uid)) throw new Error('You already belong to this household.');
      if (existing.memberUids.length >= 2) throw new Error('This household already has two members.');
      const invite = existing.invite;
      if (!invite || !invite.active) throw new Error('The invite code is invalid or has already been used.');
      if (invite.code.toUpperCase() !== code.trim().toUpperCase()) throw new Error('The invite code is invalid.');
      const accountEmail = (signedInUser.email ?? '').toLowerCase();
      if (invite.email.toLowerCase() !== accountEmail) throw new Error('This invite was issued for a different email address.');

      const updatedInvite: HouseholdInvite = {
        ...invite,
        active: false,
        createdAt: asDate(invite.createdAt),
      };
      const updated: Household = {
        ...existing,
        createdAt: asDate(existing.createdAt),
        activityStartedAt: existing.activityStartedAt ? asDate(existing.activityStartedAt) : null,
        memberUids: [...existing.memberUids, signedInUser.uid],
        invite: updatedInvite,
      };
      await setDoc(householdRef, toFirestore(updated) as Record<string, unknown>);
      const member: MemberProfile = {
        id: signedInUser.uid,
        displayName: displayName.trim() || 'Partner',
        avatarColor: null,
        remindersEnabled: true,
        manualRateOverrides: {},
        displayCurrency,
        themeID: chosenTheme,
        createdAt: new Date(),
      };
      await setDoc(
        doc(db, 'households', householdID, 'members', signedInUser.uid),
        toFirestore(member) as Record<string, unknown>
      );
      await setDoc(doc(db, 'users', signedInUser.uid), { householdID });
      localStorage.setItem(themeStorageKey(signedInUser.uid), chosenTheme);
      householdIDRef.current = householdID;
      attachHousehold(householdID);
      setPhase('ready');
    },
    [attachHousehold]
  );

  const makeInviteCode = useCallback(() => {
    const characters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    return Array.from({ length: 8 }, () => characters[Math.floor(Math.random() * characters.length)]).join('');
  }, []);

  const createInvite = useCallback(
    async (email: string) => {
      const signedInUser = userRef.current;
      const householdID = householdIDRef.current;
      if (!signedInUser || !householdID) throw new Error('Sign in and join a household first.');
      const invite: HouseholdInvite = {
        email: email.trim().toLowerCase(),
        code: makeInviteCode(),
        active: true,
        createdBy: signedInUser.uid,
        createdAt: new Date(),
      };
      await updateDoc(doc(db, 'households', householdID), { invite: toFirestore(invite) });
      return invite;
    },
    [makeInviteCode]
  );

  const setTheme = useCallback(
    async (nextTheme: ThemeID) => {
      const uid = userRef.current?.uid;
      if (!uid) return;
      setThemeState(nextTheme);
      localStorage.setItem(themeStorageKey(uid), nextTheme);
      const householdID = householdIDRef.current;
      if (householdID) {
        await updateDoc(doc(db, 'households', householdID, 'members', uid), { themeID: nextTheme });
      }
    },
    []
  );

  const setDisplayCurrency = useCallback(
    async (currency: CurrencyCode) => {
      const uid = userRef.current?.uid;
      const householdID = householdIDRef.current;
      if (!uid || !householdID) return;
      await updateDoc(doc(db, 'households', householdID, 'members', uid), {
        displayCurrency: currency,
      });
    },
    []
  );

  const toggleReminders = useCallback(
    async (enabled: boolean) => {
      const uid = userRef.current?.uid;
      const householdID = householdIDRef.current;
      if (!uid || !householdID) return;
      await updateDoc(doc(db, 'households', householdID, 'members', uid), {
        remindersEnabled: enabled,
      });
    },
    []
  );

  const setProfileScope = useCallback((scope: ProfileScope) => {
    setProfileScopeState(scope);
  }, []);

  const baseCurrency = household?.baseCurrency ?? 'CAD';
  const displayCurrency = currentMember?.displayCurrency ?? baseCurrency;

  const displayAmount = useCallback(
    (fromBaseMinor: number): DisplayAmount => {
      if (displayCurrency === baseCurrency) {
        return { amountMinor: fromBaseMinor, currency: displayCurrency, converted: false };
      }
      return {
        amountMinor: convertMinor(fromBaseMinor, baseToDisplayRate),
        currency: displayCurrency,
        converted: true,
      };
    },
    [baseCurrency, baseToDisplayRate, displayCurrency]
  );

  const scopeOwnerIds = useMemo(() => {
    if (profileScope === 'me') return [user?.uid ?? ''];
    if (profileScope === 'partner') return partner ? [partner.id] : [];
    return members.map((member) => member.id);
  }, [members, partner, profileScope, user?.uid]);

  const balances = useMemo(
    () => accountBalances(accounts, transactions, transfers, adjustments),
    [accounts, transactions, transfers, adjustments]
  );

  const allChatMessages = useMemo(() => {
    const map = new Map<string, ChatMessage>();
    for (const message of [...chatMessages, ...olderChatMessages]) map.set(message.id, message);
    return [...map.values()].sort((a, b) => a.createdAt.getTime() - b.createdAt.getTime());
  }, [chatMessages, olderChatMessages]);

  const chatDefaultAccountId = useMemo(() => {
    const uid = userRef.current?.uid;
    if (!uid) return accounts[0]?.id ?? null;
    const key = `moneyflo.chat.lastAccount.${uid}`;
    const saved = localStorage.getItem(key);
    if (saved && accounts.some((account) => account.id === saved)) return saved;
    return accounts.find((account) => account.ownerId === uid)?.id ?? accounts[0]?.id ?? null;
  }, [accounts]);

  const hasPendingChat = allChatMessages.some((message) => message.actionStatus === 'pending');

  const requireSession = useCallback((): { uid: string; householdID: string } => {
    const uid = userRef.current?.uid;
    const householdID = householdIDRef.current;
    if (!uid || !householdID) throw new Error('Sign in and join a household first.');
    return { uid, householdID };
  }, []);

  const addAccount = useCallback(
    async (input: { name: string; type: Account['type']; currency: CurrencyCode; openingBalanceMinor: number }) => {
      const { uid, householdID } = requireSession();
      const name = input.name.trim();
      if (!name) throw new Error('Enter an account name.');
      if (accounts.some((account) => account.name.toLowerCase() === name.toLowerCase())) {
        throw new Error('An account with this name already exists.');
      }
      const now = new Date();
      const account: Account = {
        id: crypto.randomUUID(),
        name,
        type: input.type,
        currency: input.currency,
        openingBalanceMinor: input.openingBalanceMinor,
        adjustmentMinor: null,
        ownerId: uid,
        createdAt: now,
        updatedAt: now,
      };
      await setDoc(doc(db, 'households', householdID, 'accounts', account.id), toFirestore(account) as Record<string, unknown>);
    },
    [accounts, requireSession]
  );

  const updateAccount = useCallback(
    async (id: string, input: { name: string; type: Account['type']; openingBalanceMinor: number }) => {
      const { uid, householdID } = requireSession();
      const existing = accounts.find((account) => account.id === id);
      if (!existing) return;
      if (existing.ownerId !== uid) throw new Error('Only the creator can change this account.');
      await updateDoc(doc(db, 'households', householdID, 'accounts', id), {
        name: input.name.trim(),
        type: input.type,
        openingBalanceMinor: input.openingBalanceMinor,
        updatedAt: Timestamp.fromDate(new Date()),
      });
    },
    [accounts, requireSession]
  );

  const deleteAccount = useCallback(
    async (id: string) => {
      const { uid, householdID } = requireSession();
      const existing = accounts.find((account) => account.id === id);
      if (!existing) return;
      if (existing.ownerId !== uid) throw new Error('Only the creator can delete this account.');
      if (
        transactions.some((tx) => tx.accountId === id) ||
        transfers.some((transfer) => transfer.sourceAccountId === id || transfer.destinationAccountId === id) ||
        bills.some((bill) => bill.accountId === id) ||
        loanPayments.some((payment) => payment.accountId === id) ||
        receivables.some((receivable) => receivable.accountId === id)
      ) {
        throw new Error('This account has activity and cannot be deleted.');
      }
      await deleteDoc(doc(db, 'households', householdID, 'accounts', id));
    },
    [accounts, bills, loanPayments, receivables, requireSession, transactions, transfers]
  );

  const addCategory = useCallback(
    async (input: { name: string; type: EntryType; emoji?: string }) => {
      const { uid, householdID } = requireSession();
      const name = input.name.trim();
      if (!name) throw new Error('Enter a category name.');
      if (categories.some((category) => category.name.toLowerCase() === name.toLowerCase())) {
        throw new Error('A category with this name already exists.');
      }
      const category: Category = {
        id: crypto.randomUUID(),
        name,
        emoji: input.emoji || null,
        type: input.type,
        isDefault: false,
        ownerId: uid,
        active: true,
      };
      await setDoc(doc(db, 'households', householdID, 'categories', category.id), toFirestore(category) as Record<string, unknown>);
    },
    [categories, requireSession]
  );

  const deleteCategory = useCallback(
    async (id: string) => {
      const { uid, householdID } = requireSession();
      const category = categories.find((item) => item.id === id);
      if (!category) return;
      if (category.isDefault || category.ownerId !== uid) throw new Error('Only the creator can delete a custom category.');
      if (transactions.some((tx) => tx.categoryId === id) || budgets.some((budget) => budget.categoryId === id)) {
        throw new Error('This category is in use and cannot be deleted.');
      }
      await deleteDoc(doc(db, 'households', householdID, 'categories', id));
    },
    [budgets, categories, requireSession, transactions]
  );

  const addTransaction = useCallback(
    async (input: {
      type: EntryType;
      amountMinor: number;
      date: Date;
      accountId: string;
      categoryId: string;
      description: string;
      note?: string;
      rate?: number;
    }) => {
      const { uid, householdID } = requireSession();
      if (input.amountMinor <= 0) throw new Error('Enter an amount greater than zero.');
      const description = input.description.trim();
      if (!description) throw new Error('Add a short description.');
      const account = accounts.find((item) => item.id === input.accountId);
      if (!account) throw new Error('Choose an account.');
      const category = categories.find((item) => item.id === input.categoryId);
      if (!category) throw new Error('Choose a category.');
      if (category.type !== input.type) throw new Error('The category does not match the transaction type.');
      const rate =
        account.currency === baseCurrency
          ? 1
          : input.rate ?? (await fetchExchangeRate(account.currency, baseCurrency));
      const now = new Date();
      const transaction: Transaction = {
        id: crypto.randomUUID(),
        type: input.type,
        amountMinor: input.amountMinor,
        date: input.date,
        accountId: input.accountId,
        categoryId: input.categoryId,
        description,
        note: input.note?.trim() || null,
        ownerId: uid,
        baseCurrency,
        lockedRate: formatRate(rate),
        baseAmountMinor: convertMinor(input.amountMinor, rate),
        rateSource: input.rate ? 'manual' : 'automatic',
        rateTimestamp: now,
        createdAt: now,
        updatedAt: now,
      };
      await setDoc(doc(db, 'households', householdID, 'transactions', transaction.id), toFirestore(transaction) as Record<string, unknown>);
      if (household && household.activityStartedAt == null) {
        await updateDoc(doc(db, 'households', householdID), {
          activityStartedAt: Timestamp.fromDate(now),
        }).catch(() => undefined);
      }
      return transaction;
    },
    [accounts, baseCurrency, categories, household, requireSession]
  );

  const updateTransaction = useCallback(
    async (
      id: string,
      input: {
        type: EntryType;
        amountMinor: number;
        date: Date;
        accountId: string;
        categoryId: string;
        description: string;
        note?: string;
        rate?: number;
      }
    ) => {
      const { uid, householdID } = requireSession();
      const existing = transactions.find((tx) => tx.id === id);
      if (!existing) return;
      if (existing.ownerId !== uid) throw new Error('Only the creator can edit this transaction.');
      if (input.amountMinor <= 0) throw new Error('Enter an amount greater than zero.');
      const account = accounts.find((item) => item.id === input.accountId);
      if (!account) throw new Error('Choose an account.');
      const category = categories.find((item) => item.id === input.categoryId);
      if (!category) throw new Error('Choose a category.');
      if (category.type !== input.type) throw new Error('The category does not match the transaction type.');
      const reopenRate =
        existing.accountId !== input.accountId ||
        monthKey(existing.date) !== monthKey(input.date) ||
        !parseRate(existing.lockedRate);
      let rate = parseRate(existing.lockedRate) ?? 1;
      if (account.currency === baseCurrency) rate = 1;
      else if (input.rate) rate = input.rate;
      else if (reopenRate) rate = await fetchExchangeRate(account.currency, baseCurrency);
      await updateDoc(doc(db, 'households', householdID, 'transactions', id), {
        type: input.type,
        amountMinor: input.amountMinor,
        date: Timestamp.fromDate(input.date),
        accountId: input.accountId,
        categoryId: input.categoryId,
        description: input.description.trim(),
        note: input.note?.trim() || null,
        lockedRate: formatRate(rate),
        baseAmountMinor: convertMinor(input.amountMinor, rate),
        rateSource: input.rate ? 'manual' : existing.rateSource,
        rateTimestamp: Timestamp.fromDate(new Date()),
        updatedAt: Timestamp.fromDate(new Date()),
      });
    },
    [accounts, baseCurrency, categories, requireSession, transactions]
  );

  const deleteTransaction = useCallback(
    async (id: string) => {
      const { uid, householdID } = requireSession();
      const existing = transactions.find((tx) => tx.id === id);
      if (!existing) return;
      if (existing.ownerId !== uid) throw new Error('Only the creator can delete this transaction.');
      await deleteDoc(doc(db, 'households', householdID, 'transactions', id));
    },
    [requireSession, transactions]
  );

  const addTransfer = useCallback(
    async (input: {
      sourceAccountId: string;
      destinationAccountId: string;
      amountMinor: number;
      date: Date;
      note?: string;
      rate?: number;
    }) => {
      const { uid, householdID } = requireSession();
      if (input.amountMinor <= 0) throw new Error('Enter an amount greater than zero.');
      if (input.sourceAccountId === input.destinationAccountId) throw new Error('Choose two different accounts.');
      const source = accounts.find((account) => account.id === input.sourceAccountId);
      const destination = accounts.find((account) => account.id === input.destinationAccountId);
      if (!source || !destination) throw new Error('Choose both accounts.');
      const rate =
        source.currency === destination.currency
          ? 1
          : input.rate ?? (await fetchExchangeRate(source.currency, destination.currency));
      const now = new Date();
      const transfer: Transfer = {
        id: crypto.randomUUID(),
        sourceAccountId: source.id,
        destinationAccountId: destination.id,
        sourceAmountMinor: input.amountMinor,
        sourceCurrency: source.currency,
        destinationAmountMinor: convertMinor(input.amountMinor, rate),
        destinationCurrency: destination.currency,
        lockedRate: formatRate(rate),
        rateSource: input.rate ? 'manual' : 'automatic',
        rateTimestamp: now,
        date: input.date,
        note: input.note?.trim() || null,
        ownerId: uid,
        createdAt: now,
        updatedAt: now,
      };
      await setDoc(doc(db, 'households', householdID, 'transfers', transfer.id), toFirestore(transfer) as Record<string, unknown>);
    },
    [accounts, requireSession]
  );

  const addBudget = useCallback(
    async (categoryId: string, limitMinor: number, month: string) => {
      const { uid, householdID } = requireSession();
      if (limitMinor <= 0) throw new Error('Enter a budget greater than zero.');
      const category = categories.find((item) => item.id === categoryId);
      if (!category || category.type !== 'expense') throw new Error('Choose an expense category.');
      const id = `${uid}_${categoryId}_${month}`;
      const existing = budgets.find((budget) => budget.id === id);
      const now = new Date();
      const budget: MonthlyBudget = {
        id,
        ownerId: uid,
        categoryId,
        month,
        limitMinor,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      };
      await setDoc(doc(db, 'households', householdID, 'budgets', id), toFirestore(budget) as Record<string, unknown>);
    },
    [budgets, categories, requireSession]
  );

  const addGoal = useCallback(
    async (input: { name: string; targetMinor: number; targetDate?: Date | null; emoji?: string }) => {
      const { uid, householdID } = requireSession();
      if (!input.name.trim()) throw new Error('Enter a goal name.');
      if (input.targetMinor <= 0) throw new Error('Enter a target greater than zero.');
      const now = new Date();
      const goal: SavingsGoal = {
        id: crypto.randomUUID(),
        name: input.name.trim(),
        emoji: input.emoji || null,
        targetMinor: input.targetMinor,
        targetDate: input.targetDate ?? null,
        ownerId: uid,
        status: 'active',
        createdAt: now,
        updatedAt: now,
      };
      await setDoc(doc(db, 'households', householdID, 'savingsGoals', goal.id), toFirestore(goal) as Record<string, unknown>);
    },
    [requireSession]
  );

  const addContribution = useCallback(
    async (input: { goalId: string; amountMinor: number; date: Date; note?: string }) => {
      const { uid, householdID } = requireSession();
      const goal = goals.find((item) => item.id === input.goalId);
      if (!goal || goal.ownerId !== uid) throw new Error('Only the goal owner can add contributions.');
      if (input.amountMinor <= 0) throw new Error('Enter an amount greater than zero.');
      const contribution: GoalContribution = {
        id: crypto.randomUUID(),
        goalId: input.goalId,
        amountMinor: input.amountMinor,
        date: input.date,
        note: input.note?.trim() || null,
        ownerId: uid,
        createdAt: new Date(),
      };
      await setDoc(
        doc(db, 'households', householdID, 'goalContributions', contribution.id),
        toFirestore(contribution) as Record<string, unknown>
      );
    },
    [goals, requireSession]
  );

  const addLoan = useCallback(
    async (input: { name: string; balanceMinor: number; annualRate?: number }) => {
      const { uid, householdID } = requireSession();
      if (!input.name.trim()) throw new Error('Enter a loan name.');
      if (input.balanceMinor <= 0) throw new Error('Enter a balance greater than zero.');
      const now = new Date();
      const loan: Loan = {
        id: crypto.randomUUID(),
        name: input.name.trim(),
        balanceMinor: input.balanceMinor,
        annualRate: input.annualRate != null ? formatRate(input.annualRate) : null,
        ownerId: uid,
        status: 'active',
        createdAt: now,
        updatedAt: now,
      };
      await setDoc(doc(db, 'households', householdID, 'loans', loan.id), toFirestore(loan) as Record<string, unknown>);
    },
    [requireSession]
  );

  const updateLoan = useCallback(
    async (id: string, input: { name: string; balanceMinor: number; annualRate?: number }) => {
      const { uid, householdID } = requireSession();
      const loan = loans.find((item) => item.id === id);
      if (!loan || loan.ownerId !== uid) throw new Error('Only the creator can edit this loan.');
      await updateDoc(doc(db, 'households', householdID, 'loans', id), {
        name: input.name.trim(),
        balanceMinor: input.balanceMinor,
        annualRate: input.annualRate != null ? formatRate(input.annualRate) : null,
        status: input.balanceMinor === 0 ? 'paidOff' : 'active',
        updatedAt: Timestamp.fromDate(new Date()),
      });
    },
    [loans, requireSession]
  );

  const logLoanPayment = useCallback(
    async (input: { loanId: string; amountMinor: number; date: Date; accountId?: string }) => {
      const { uid, householdID } = requireSession();
      const loan = loans.find((item) => item.id === input.loanId);
      if (!loan || loan.ownerId !== uid) throw new Error('Only the loan owner can log payments.');
      if (input.amountMinor <= 0) throw new Error('Enter an amount greater than zero.');
      if (input.amountMinor > loan.balanceMinor) throw new Error('The payment cannot exceed the outstanding balance.');
      if (input.date.getTime() > Date.now()) throw new Error('Payments cannot be dated in the future.');
      const account = input.accountId ? accounts.find((item) => item.id === input.accountId) : undefined;
      const rate = account && account.currency !== baseCurrency
        ? await fetchExchangeRate(baseCurrency, account.currency)
        : 1;
      const accountAmountMinor = account ? convertMinor(input.amountMinor, rate) : null;
      const now = new Date();
      const adjustmentID = account ? crypto.randomUUID() : null;
      const payment: LoanPayment = {
        id: crypto.randomUUID(),
        loanId: loan.id,
        amountMinor: input.amountMinor,
        date: input.date,
        accountId: account?.id ?? null,
        accountAmountMinor,
        accountCurrency: account?.currency ?? null,
        lockedRate: account ? formatRate(rate) : null,
        rateSource: 'automatic',
        rateTimestamp: now,
        adjustmentId: adjustmentID,
        ownerId: uid,
        createdAt: now,
      };
      const newBalance = loan.balanceMinor - input.amountMinor;
      const batch = writeBatch(db);
      batch.set(doc(db, 'households', householdID, 'loanPayments', payment.id), toFirestore(payment) as Record<string, unknown>);
      batch.update(doc(db, 'households', householdID, 'loans', loan.id), {
        balanceMinor: newBalance,
        status: newBalance === 0 ? 'paidOff' : 'active',
        updatedAt: Timestamp.fromDate(now),
      });
      if (account && accountAmountMinor != null && adjustmentID) {
        const adjustment: AccountAdjustment = {
          id: adjustmentID,
          accountId: account.id,
          amountMinor: -accountAmountMinor,
          date: input.date,
          note: `Loan payment: ${loan.name}`,
          ownerId: uid,
          createdAt: now,
        };
        batch.set(
          doc(db, 'households', householdID, 'accountAdjustments', adjustmentID),
          toFirestore(adjustment) as Record<string, unknown>
        );
      }
      await batch.commit();
    },
    [accounts, baseCurrency, loans, requireSession]
  );

  const addBill = useCallback(
    async (input: {
      name: string;
      amountMinor: number;
      dueDate: Date;
      recurrence: Bill['recurrence'];
      categoryId: string;
      accountId: string;
      reminderDaysBefore: number;
      remindersEnabled: boolean;
    }) => {
      const { uid, householdID } = requireSession();
      if (!input.name.trim()) throw new Error('Enter a bill name.');
      if (input.amountMinor <= 0) throw new Error('Enter an amount greater than zero.');
      if (!accounts.some((account) => account.id === input.accountId)) throw new Error('Choose an account.');
      const category = categories.find((item) => item.id === input.categoryId);
      if (!category || category.type !== 'expense') throw new Error('Choose an expense category.');
      const now = new Date();
      const bill: Bill = {
        id: crypto.randomUUID(),
        name: input.name.trim(),
        amountMinor: input.amountMinor,
        dueDate: input.dueDate,
        recurrence: input.recurrence,
        categoryId: input.categoryId,
        accountId: input.accountId,
        reminderDaysBefore: Math.max(0, input.reminderDaysBefore),
        remindersEnabled: input.remindersEnabled,
        ownerId: uid,
        createdAt: now,
        updatedAt: now,
      };
      await setDoc(doc(db, 'households', householdID, 'bills', bill.id), toFirestore(bill) as Record<string, unknown>);
    },
    [accounts, categories, requireSession]
  );

  const payBill = useCallback(
    async (bill: Bill) => {
      const { uid, householdID } = requireSession();
      const liveBill = bills.find((item) => item.id === bill.id);
      if (!liveBill) return;
      if (liveBill.ownerId !== uid) throw new Error('Only the bill owner can mark it paid.');
      const dueDate = billCurrentDueDate(liveBill, billPayments, liveBill.id);
      const periodKey = billPeriodKey(dueDate, liveBill.recurrence);
      if (billPayments.some((payment) => payment.billId === liveBill.id && payment.periodKey === periodKey)) {
        throw new Error('This bill is already marked paid for that period.');
      }
      const account = accounts.find((item) => item.id === liveBill.accountId);
      if (!account) throw new Error('Choose a valid account for this bill.');
      // Bill amounts are stored in household base currency. Convert to the
      // paying account's currency before writing the ledger transaction, and
      // lock the inverse rate so the base amount stays fixed.
      const baseToAccountRate =
        account.currency === baseCurrency ? 1 : await fetchExchangeRate(baseCurrency, account.currency);
      const accountAmountMinor =
        account.currency === baseCurrency
          ? liveBill.amountMinor
          : convertMinor(liveBill.amountMinor, baseToAccountRate);
      const transaction = await addTransaction({
        type: 'expense',
        amountMinor: accountAmountMinor,
        date: new Date(),
        accountId: liveBill.accountId,
        categoryId: liveBill.categoryId,
        description: liveBill.name,
        note: 'Bill payment',
        rate: account.currency === baseCurrency ? undefined : 1 / baseToAccountRate,
      });
      const now = new Date();
      const payment: BillPayment = {
        id: crypto.randomUUID(),
        billId: liveBill.id,
        periodKey,
        dueDate,
        amountMinor: liveBill.amountMinor,
        paidById: uid,
        paidAt: now,
        transactionId: transaction.id,
        ownerId: uid,
        createdAt: now,
      };
      await setDoc(
        doc(db, 'households', householdID, 'billPayments', payment.id),
        toFirestore(payment) as Record<string, unknown>
      );
    },
    [accounts, addTransaction, baseCurrency, billPayments, bills, requireSession]
  );

  const deleteBill = useCallback(
    async (bill: Bill) => {
      const { uid, householdID } = requireSession();
      if (bill.ownerId !== uid) throw new Error('Only the creator can delete this bill.');
      await deleteDoc(doc(db, 'households', householdID, 'bills', bill.id));
    },
    [requireSession]
  );

  const addReceivable = useCallback(
    async (input: { name: string; amountMinor: number; date: Date; note?: string; accountId?: string }) => {
      const { uid, householdID } = requireSession();
      if (!input.name.trim()) throw new Error('Enter who owes you or what the money was for.');
      if (input.amountMinor <= 0) throw new Error('Enter an amount greater than zero.');
      if (input.accountId && !accounts.some((account) => account.id === input.accountId)) {
        throw new Error('Choose an account.');
      }
      const now = new Date();
      const receivable: Receivable = {
        id: crypto.randomUUID(),
        name: input.name.trim(),
        amountMinor: input.amountMinor,
        date: input.date,
        note: input.note?.trim() || null,
        accountId: input.accountId ?? null,
        status: 'active',
        ownerId: uid,
        createdAt: now,
        updatedAt: now,
      };
      const batch = writeBatch(db);
      batch.set(doc(db, 'households', householdID, 'receivables', receivable.id), toFirestore(receivable) as Record<string, unknown>);
      if (input.accountId) {
        const account = accounts.find((item) => item.id === input.accountId);
        if (!account) throw new Error('Choose a valid account.');
        const baseToAccountRate =
          account.currency === baseCurrency ? 1 : await fetchExchangeRate(baseCurrency, account.currency);
        const adjustment: AccountAdjustment = {
          id: crypto.randomUUID(),
          accountId: input.accountId,
          amountMinor:
            account.currency === baseCurrency
              ? -input.amountMinor
              : -convertMinor(input.amountMinor, baseToAccountRate),
          date: input.date,
          note: `Money lent: ${receivable.name}`,
          ownerId: uid,
          createdAt: now,
        };
        batch.set(
          doc(db, 'households', householdID, 'accountAdjustments', adjustment.id),
          toFirestore(adjustment) as Record<string, unknown>
        );
      }
      await batch.commit();
    },
    [accounts, baseCurrency, requireSession]
  );

  const recordReceivablePayment = useCallback(
    async (input: { receivableId: string; amountMinor: number; date: Date; note?: string; accountId?: string }) => {
      const { uid, householdID } = requireSession();
      const receivable = receivables.find((item) => item.id === input.receivableId);
      if (!receivable || receivable.ownerId !== uid) throw new Error('Only the creator can record this payment.');
      if (input.amountMinor <= 0) throw new Error('Enter an amount greater than zero.');
      const received = receivablePayments
        .filter((payment) => payment.receivableId === receivable.id)
        .reduce((sum, payment) => sum + payment.amountMinor, 0);
      if (input.amountMinor > Math.max(receivable.amountMinor - received, 0)) {
        throw new Error('The payment cannot exceed the outstanding amount.');
      }
      const now = new Date();
      const payment: ReceivablePayment = {
        id: crypto.randomUUID(),
        receivableId: receivable.id,
        amountMinor: input.amountMinor,
        date: input.date,
        note: input.note?.trim() || null,
        accountId: input.accountId ?? null,
        ownerId: uid,
        createdAt: now,
      };
      const batch = writeBatch(db);
      batch.set(
        doc(db, 'households', householdID, 'receivablePayments', payment.id),
        toFirestore(payment) as Record<string, unknown>
      );
      if (input.accountId) {
        const account = accounts.find((item) => item.id === input.accountId);
        if (!account) throw new Error('Choose a valid account.');
        const baseToAccountRate =
          account.currency === baseCurrency ? 1 : await fetchExchangeRate(baseCurrency, account.currency);
        const adjustment: AccountAdjustment = {
          id: crypto.randomUUID(),
          accountId: input.accountId,
          amountMinor:
            account.currency === baseCurrency
              ? input.amountMinor
              : convertMinor(input.amountMinor, baseToAccountRate),
          date: input.date,
          note: `Received: ${receivable.name}`,
          ownerId: uid,
          createdAt: now,
        };
        batch.set(
          doc(db, 'households', householdID, 'accountAdjustments', adjustment.id),
          toFirestore(adjustment) as Record<string, unknown>
        );
      }
      const newReceived = received + input.amountMinor;
      if (newReceived >= receivable.amountMinor) {
        batch.update(doc(db, 'households', householdID, 'receivables', receivable.id), {
          status: 'settled',
          updatedAt: Timestamp.fromDate(now),
        });
      }
      await batch.commit();
    },
    [accounts, baseCurrency, receivablePayments, receivables, requireSession]
  );

  const deleteReceivable = useCallback(
    async (receivable: Receivable) => {
      const { uid, householdID } = requireSession();
      if (receivable.ownerId !== uid) throw new Error('Only the creator can delete this receivable.');
      if (receivablePayments.some((payment) => payment.receivableId === receivable.id)) {
        throw new Error('This receivable already has payments. Settle it instead of deleting.');
      }
      if (receivable.accountId) {
        const account = accounts.find((item) => item.id === receivable.accountId);
        if (account) {
          const baseToAccountRate =
            account.currency === baseCurrency ? 1 : await fetchExchangeRate(baseCurrency, account.currency);
          const adjustment: AccountAdjustment = {
            id: crypto.randomUUID(),
            accountId: account.id,
            amountMinor:
              account.currency === baseCurrency
                ? receivable.amountMinor
                : convertMinor(receivable.amountMinor, baseToAccountRate),
            date: new Date(),
            note: `Receivable deleted: ${receivable.name}`,
            ownerId: uid,
            createdAt: new Date(),
          };
          await setDoc(
            doc(db, 'households', householdID, 'accountAdjustments', adjustment.id),
            toFirestore(adjustment) as Record<string, unknown>
          );
        }
      }
      await deleteDoc(doc(db, 'households', householdID, 'receivables', receivable.id));
    },
    [accounts, baseCurrency, receivablePayments, requireSession]
  );

  /* ----------------------------- Chat ----------------------------- */

  const saveChatMessage = useCallback(async (message: ChatMessage) => {
    const { uid, householdID } = requireSession();
    await setDoc(
      doc(db, 'households', householdID, 'memberChats', uid, 'messages', message.id),
      toFirestore(message) as Record<string, unknown>
    );
  }, [requireSession]);

  const sendChatMessage = useCallback(
    async (text: string) => {
      const { uid } = requireSession();
      const trimmed = text.trim();
      if (!trimmed) return;
      const draft = chatDraftFromText(trimmed, categories, accounts, uid, chatDefaultAccountId);
      const message: ChatMessage = {
        id: crypto.randomUUID(),
        ownerId: uid,
        text: trimmed,
        kind: 'text',
        receiptFilename: null,
        createdAt: new Date(),
        draft,
        actionStatus: draft ? 'pending' : 'none',
        transactionId: null,
      };
      await saveChatMessage(message);
      if (draft?.accountId) localStorage.setItem(`moneyflo.chat.lastAccount.${uid}`, draft.accountId);
    },
    [accounts, categories, chatDefaultAccountId, requireSession, saveChatMessage]
  );

  const sendChatReceipt = useCallback(
    async (dataUrl: string) => {
      const { uid } = requireSession();
      const id = crypto.randomUUID();
      const filename = `${id}.jpg`;
      await putChatImage(filename, dataUrl);
      let ocrText = '';
      try {
        const { createWorker } = await import('tesseract.js');
        const worker = await createWorker('eng');
        const result = await worker.recognize(dataUrl);
        ocrText = result.data.text || '';
        await worker.terminate();
      } catch {
        ocrText = '';
      }
      const parsed = parseReceiptText(ocrText);
      const draft = chatDraftFromReceipt(
        ocrText,
        parsed.merchant,
        parsed.totalMinor ?? null,
        parsed.date ?? null,
        categories,
        accounts,
        uid,
        chatDefaultAccountId
      );
      const message: ChatMessage = {
        id,
        ownerId: uid,
        text: parsed.merchant ?? 'Receipt',
        kind: 'receipt',
        receiptFilename: filename,
        createdAt: new Date(),
        draft,
        actionStatus: 'pending',
        transactionId: null,
      };
      await saveChatMessage(message);
    },
    [accounts, categories, chatDefaultAccountId, requireSession, saveChatMessage]
  );

  const confirmChatAction = useCallback(
    async (input: {
      messageId: string;
      type: EntryType;
      amountMinor: number;
      accountId: string;
      categoryId: string;
      date: Date;
      description: string;
    }) => {
      const { uid } = requireSession();
      const message = allChatMessages.find((item) => item.id === input.messageId);
      if (!message || message.actionStatus !== 'pending') return;
      const transaction = await addTransaction({
        type: input.type,
        amountMinor: input.amountMinor,
        date: input.date,
        accountId: input.accountId,
        categoryId: input.categoryId,
        description: input.description.trim() || 'Money Chat',
        note: 'From Money Chat',
      });
      const updated: ChatMessage = {
        ...message,
        actionStatus: 'confirmed',
        transactionId: transaction.id,
        draft: {
          type: input.type,
          amountMinor: input.amountMinor,
          accountId: input.accountId,
          categoryId: input.categoryId,
          date: input.date,
          description: input.description.trim(),
        },
      };
      await saveChatMessage(updated);
      localStorage.setItem(`moneyflo.chat.lastAccount.${uid}`, input.accountId);
    },
    [addTransaction, allChatMessages, requireSession, saveChatMessage]
  );

  const dismissChatAction = useCallback(
    async (messageId: string) => {
      const message = allChatMessages.find((item) => item.id === messageId);
      if (!message) return;
      await saveChatMessage({ ...message, actionStatus: 'dismissed' });
    },
    [allChatMessages, saveChatMessage]
  );

  const deleteChatMessage = useCallback(
    async (id: string) => {
      const { uid, householdID } = requireSession();
      const message = allChatMessages.find((item) => item.id === id);
      if (!message) return;
      await deleteDoc(doc(db, 'households', householdID, 'memberChats', uid, 'messages', id));
      await deleteChatImage(message.receiptFilename);
      setChatMessages((messages) => messages.filter((item) => item.id !== id));
      setOlderChatMessages((messages) => messages.filter((item) => item.id !== id));
    },
    [allChatMessages, requireSession]
  );

  const clearChat = useCallback(async () => {
    const { uid, householdID } = requireSession();
    const messages = allChatMessages;
    await clearChatImages();
    await Promise.all(
      messages.map((message) =>
        deleteDoc(doc(db, 'households', householdID, 'memberChats', uid, 'messages', message.id))
      )
    );
    setChatMessages([]);
    setOlderChatMessages([]);
  }, [allChatMessages, requireSession]);

  const loadOlderChatMessages = useCallback(async () => {
    const { uid, householdID } = requireSession();
    const all = allChatMessages;
    const oldest = all[0]?.createdAt;
    if (!oldest) return;
    const snapshot = await new Promise<ChatMessage[]>((resolve, reject) => {
      const q = query(
        collection(db, 'households', householdID, 'memberChats', uid, 'messages'),
        where('createdAt', '<', Timestamp.fromDate(oldest)),
        orderBy('createdAt', 'desc'),
        limit(50)
      );
      const unsubscribe = onSnapshot(
        q,
        (result) => {
          unsubscribe();
          resolve(
            result.docs.map((item) => {
              const data = normalizeDates(
                { ...(item.data() as Record<string, unknown>), id: item.id },
                ['createdAt']
              ) as unknown as ChatMessage;
              if (data.draft) {
                data.draft = {
                  ...data.draft,
                  date: asDate((data.draft as unknown as Record<string, unknown>).date),
                };
              }
              return data;
            })
          );
        },
        reject
      );
    });
    const known = new Set(all.map((message) => message.id));
    setOlderChatMessages((current) => [...current, ...snapshot.filter((message) => !known.has(message.id))]);
  }, [allChatMessages, requireSession]);

  const value: AppContextValue = {
    user,
    phase,
    household,
    members,
    currentMember,
    partner,
    accounts,
    categories,
    transactions,
    transfers,
    budgets,
    goals,
    contributions,
    loans,
    loanPayments,
    bills,
    billPayments,
    receivables,
    receivablePayments,
    adjustments,
    chatMessages,
    olderChatMessages,
    balances,
    profileScope,
    theme,
    displayCurrency,
    syncState,
    error,
    clearError,
    setProfileScope,
    signIn,
    signUp,
    signInWithGoogle,
    setPassword,
    signOut,
    createHousehold,
    joinHousehold,
    createInvite,
    setTheme,
    setDisplayCurrency,
    toggleReminders,
    addAccount,
    updateAccount,
    deleteAccount,
    addCategory,
    deleteCategory,
    addTransaction,
    updateTransaction,
    deleteTransaction,
    addTransfer,
    addBudget,
    addGoal,
    addContribution,
    addLoan,
    updateLoan,
    logLoanPayment,
    addBill,
    payBill,
    deleteBill,
    addReceivable,
    recordReceivablePayment,
    deleteReceivable,
    sendChatMessage,
    sendChatReceipt,
    confirmChatAction,
    dismissChatAction,
    deleteChatMessage,
    clearChat,
    loadOlderChatMessages,
    displayAmount,
    allChatMessages,
    hasPendingChat,
    chatDefaultAccountId,
    profileName: currentMember?.displayName ?? 'you',
    scopeOwnerIds,
  } as AppContextValue;

  return <AppContext.Provider value={value}>{children}</AppContext.Provider>;
}
