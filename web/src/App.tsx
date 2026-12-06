import { useEffect, useState } from 'react';
import { Icon, TabBar, TopBar } from './components';
import { useApp } from './store';
import { copy } from './theme';
import { AuthScreen, HouseholdSetupScreen } from './screens/AuthScreens';
import { DashboardScreen } from './screens/Dashboard';
import { TransactionsScreen } from './screens/Transactions';
import { BudgetsScreen } from './screens/Budgets';
import { AccountsScreen } from './screens/Accounts';
import { ChatScreen } from './screens/Chat';
import { CategoriesScreen, MoreScreen, SettingsScreen } from './screens/MoreSettings';
import { StatementImportScreen } from './screens/StatementImport';
import {
  BillsScreen,
  GoalsScreen,
  LoansScreen,
  NetWorthScreen,
  ReceivablesScreen,
  SummariesScreen,
} from './screens/Planning';

const TABS = ['home', 'moves', 'budgets', 'empire', 'more'] as const;
type Tab = (typeof TABS)[number];

const OVERLAYS = [
  'chat',
  'accounts',
  'goals',
  'loans',
  'bills',
  'receivables',
  'summaries',
  'import',
  'settings',
  'categories',
] as const;
type Overlay = (typeof OVERLAYS)[number];

const OVERLAY_TITLES: Record<Overlay, [string, string]> = {
  chat: ['Money Chat', 'The Wire'],
  accounts: ['Money Pots', 'Stashes'],
  goals: ['Dream Funds', 'Stack Season'],
  loans: ['Damage Control', 'Damage Report'],
  bills: ['Bills', 'Bills'],
  receivables: ['Collections', 'Collections'],
  summaries: ['Money Tea', 'The Playbook'],
  import: ['Import statement', 'Statement drop'],
  settings: ['Vibe Settings', 'The Crib'],
  categories: ['Categories', 'Categories'],
};

/** Overlays that already render their own back arrow inside the screen. */
const SELF_HEADERED: Overlay[] = ['chat', 'settings', 'categories'];

export default function App() {
  const { user, phase, theme, error, clearError, syncState, hasPendingChat } = useApp();
  const [tab, setTab] = useState<Tab>('home');
  const [overlay, setOverlay] = useState<Overlay | null>(null);

  useEffect(() => {
    window.scrollTo(0, 0);
  }, [tab, overlay]);

  // Never carry one member's last screen into another member's session.
  useEffect(() => {
    setTab('home');
    setOverlay(null);
  }, [user?.uid]);

  if (phase === 'loading') {
    return (
      <div className="splash">
        <div className="brand-mark" style={{ width: 54, height: 54, fontSize: 25 }}>M</div>
        <div className="brand" style={{ letterSpacing: '0.28em' }}>MONEYFLO</div>
        <span className="tiny muted">{copy(theme, 'Getting your coins in order…', 'Warming up the empire…')}</span>
        <span className="spinner" style={{ marginTop: 4 }} />
      </div>
    );
  }

  if (phase === 'signedOut') return <AuthScreen />;
  if (phase === 'needsHousehold') return <HouseholdSetupScreen />;

  const navigate = (screen: string) => {
    if ((TABS as readonly string[]).includes(screen)) {
      setTab(screen as Tab);
      setOverlay(null);
      return;
    }
    if ((OVERLAYS as readonly string[]).includes(screen)) {
      setOverlay(screen as Overlay);
    }
  };

  const back = () => setOverlay(null);

  const renderOverlay = (screen: Overlay) => {
    switch (screen) {
      case 'chat':
        return <ChatScreen onBack={back} />;
      case 'accounts':
        return <AccountsScreen />;
      case 'goals':
        return <GoalsScreen />;
      case 'loans':
        return <LoansScreen />;
      case 'bills':
        return <BillsScreen />;
      case 'receivables':
        return <ReceivablesScreen />;
      case 'summaries':
        return <SummariesScreen />;
      case 'import':
        return <StatementImportScreen />;
      case 'settings':
        return <SettingsScreen onNavigate={navigate} />;
      case 'categories':
        return <CategoriesScreen onBack={back} />;
    }
  };

  const renderTab = () => {
    switch (tab) {
      case 'home':
        return (
          <DashboardScreen
            onOpenGoals={() => setOverlay('goals')}
            onOpenAccounts={() => setOverlay('accounts')}
            onOpenMoves={() => setTab('moves')}
            onOpenChat={() => setOverlay('chat')}
          />
        );
      case 'moves':
        return <TransactionsScreen />;
      case 'budgets':
        return <BudgetsScreen />;
      case 'empire':
        return <EmpireScreen onNavigate={navigate} />;
      case 'more':
        return <MoreScreen onNavigate={navigate} onChat={() => setOverlay('chat')} />;
    }
  };

  const overlayTitle = overlay ? OVERLAY_TITLES[overlay] : null;
  const showSelfHeader = overlay ? SELF_HEADERED.includes(overlay) : false;

  return (
    <div className={`app-shell${overlay == null ? '' : ' no-tabs'}`}>
      {overlay == null ? (
        <TopBar onChat={() => setOverlay('chat')} pendingChat={hasPendingChat} />
      ) : !showSelfHeader && overlayTitle ? (
        <header
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: 10,
            padding: 'calc(12px + env(safe-area-inset-top)) 0 8px',
          }}
        >
          <button className="icon-button ghost" onClick={back} aria-label="Back">
            <Icon name="chevron" size={18} style={{ transform: 'rotate(180deg)' }} />
          </button>
          <div>
            <div className="eyebrow">MONEYFLO</div>
            <strong style={{ fontSize: 15 }}>{copy(theme, overlayTitle[0], overlayTitle[1])}</strong>
          </div>
        </header>
      ) : null}

      {syncState === 'offline' || syncState === 'localOnly' ? (
        <div className="sync-chip">
          <span className="sync-dot" />
          {syncState === 'offline' ? 'Offline — showing your last synced data' : 'Saved on this device'}
        </div>
      ) : syncState === 'pending' ? (
        <div className="sync-chip">
          <span className="sync-dot pending" />
          Syncing…
        </div>
      ) : null}

      {error ? (
        <div className="error-banner" role="alert">
          <span style={{ flex: 1 }}>{error}</span>
          <button className="link-button" onClick={clearError} aria-label="Dismiss error">Dismiss</button>
        </div>
      ) : null}

      <main>{overlay ? renderOverlay(overlay) : renderTab()}</main>

      {overlay == null ? <TabBar active={tab} onChange={navigate} /> : null}
    </div>
  );
}

function EmpireScreen({ onNavigate }: { onNavigate: (screen: string) => void }) {
  const { theme } = useApp();
  const rows: { id: string; label: string; sub: string; icon: 'target' | 'card' | 'calendar' | 'wallet' | 'building' | 'empire' }[] = [
    { id: 'goals', label: copy(theme, 'Dream Funds', 'Stack Season'), sub: 'Dream funds and contributions', icon: 'target' },
    { id: 'loans', label: copy(theme, 'Damage Control', 'Damage Report'), sub: 'Debt payoff plan', icon: 'card' },
    { id: 'bills', label: 'Bills', sub: 'Upcoming and recurring', icon: 'calendar' },
    { id: 'receivables', label: 'Collections', sub: 'Money owed to you', icon: 'wallet' },
    { id: 'accounts', label: copy(theme, 'Money Pots', 'Stashes'), sub: 'Balances and transfers', icon: 'building' },
    { id: 'summaries', label: copy(theme, 'Money Tea', 'The Playbook'), sub: 'Monthly breakdown and history', icon: 'empire' },
  ];
  return (
    <>
      <NetWorthScreen />
      <section className="section">
        <div className="section-head"><h2>Plan the next move</h2></div>
        <div className="list">
          {rows.map((row) => (
            <button key={row.id} className="row" style={{ width: '100%', textAlign: 'left' }} onClick={() => onNavigate(row.id)}>
              <span className="icon-tile symbol"><Icon name={row.icon} size={17} /></span>
              <span className="row-main">
                <span className="row-title">{row.label}</span>
                <span className="row-sub">{row.sub}</span>
              </span>
              <Icon name="chevron" size={15} />
            </button>
          ))}
        </div>
      </section>
    </>
  );
}
