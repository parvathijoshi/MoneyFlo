import { useState } from 'react';
import { createPortal } from 'react-dom';
import type { CSSProperties, ReactNode } from 'react';
import { useApp } from './store';
import { formatMoney } from './money';
import { copy, themeBackground, themeLabel } from './theme';
import type { ProfileScope, ThemeID } from './types';

type IconName =
  | 'home'
  | 'moves'
  | 'budgets'
  | 'empire'
  | 'more'
  | 'chat'
  | 'plus'
  | 'transfer'
  | 'close'
  | 'camera'
  | 'photo'
  | 'send'
  | 'trash'
  | 'target'
  | 'building'
  | 'calendar'
  | 'card'
  | 'wallet'
  | 'arrowUp'
  | 'arrowDown'
  | 'check'
  | 'chevron'
  | 'settings'
  | 'signout'
  | 'eye'
  | 'eyeOff'
  | 'spark';

const paths: Record<IconName, ReactNode> = {
  home: <path d="M3 10.8 12 3l9 7.8v9.2a1 1 0 0 1-1 1h-5.2v-6H9.2v6H4a1 1 0 0 1-1-1z" />,
  moves: (
    <>
      <path d="M7 4h10M7 9h10M7 14h6" />
      <path d="M4 3.5h16v13H4z" />
      <path d="M8 20h8" />
    </>
  ),
  budgets: (
    <>
      <path d="M12 3a9 9 0 1 0 9 9h-9z" />
      <path d="M14 3a7 7 0 0 1 7 7h-7z" />
    </>
  ),
  empire: <path d="m3 17 6-6 4 4 7-8 2 2-9 10-4-4-4 4z" />,
  more: (
    <>
      <circle cx="5" cy="12" r="1.6" />
      <circle cx="12" cy="12" r="1.6" />
      <circle cx="19" cy="12" r="1.6" />
    </>
  ),
  chat: (
    <>
      <path d="M4 5h11a3 3 0 0 1 3 3v4a3 3 0 0 1-3 3H9l-5 4z" />
      <path d="M20 8v5a3 3 0 0 1-3 3h-2" />
    </>
  ),
  plus: <path d="M12 5v14M5 12h14" />,
  transfer: <path d="M4 8h14l-3-3M20 16H6l3 3" />,
  close: <path d="m6 6 12 12M18 6 6 18" />,
  camera: (
    <>
      <path d="M4 8h3l1.5-2h7L17 8h3v11H4z" />
      <circle cx="12" cy="13" r="3.4" />
    </>
  ),
  photo: (
    <>
      <rect x="3" y="4" width="18" height="16" rx="2" />
      <circle cx="8.5" cy="9" r="1.5" />
      <path d="m5 18 5-5 3 3 2-2 4 4" />
    </>
  ),
  send: <path d="M12 19V5m0 0-6 6m6-6 6 6" />,
  trash: (
    <>
      <path d="M4 7h16M9 7V4h6v3M7 7l1 13h8l1-13" />
    </>
  ),
  target: (
    <>
      <circle cx="12" cy="12" r="8" />
      <circle cx="12" cy="12" r="4" />
      <circle cx="12" cy="12" r="1" />
    </>
  ),
  building: (
    <>
      <path d="M4 21V8l8-4 8 4v13" />
      <path d="M8 21v-6h3v6M13 21v-6h3v6M4 21h16" />
    </>
  ),
  calendar: (
    <>
      <rect x="3" y="5" width="18" height="16" rx="2" />
      <path d="M3 9h18M8 3v4M16 3v4" />
    </>
  ),
  card: (
    <>
      <rect x="3" y="5" width="18" height="14" rx="2" />
      <path d="M3 10h18M7 15h3" />
    </>
  ),
  wallet: (
    <>
      <path d="M4 6h14a2 2 0 0 1 2 2v10H4z" />
      <path d="M4 6V5a2 2 0 0 1 2-2h11M16 12h4" />
    </>
  ),
  arrowUp: <path d="M12 19V5m0 0-6 6m6-6 6 6" />,
  arrowDown: <path d="M12 5v14m0 0 6-6m-6 6-6-6" />,
  check: <path d="m5 12 4 4L19 6" />,
  chevron: <path d="m9 6 6 6-6 6" />,
  settings: (
    <>
      <circle cx="12" cy="12" r="3" />
      <path d="M19 12a7 7 0 0 0-.1-1l2-1.5-2-3.4-2.4 1a7 7 0 0 0-1.7-1L14.5 3h-5l-.3 3.1a7 7 0 0 0-1.7 1l-2.4-1-2 3.4L5 11a7 7 0 0 0 0 2l-2 1.5 2 3.4 2.4-1a7 7 0 0 0 1.7 1l.3 3.1h5l.3-3.1a7 7 0 0 0 1.7-1l2.4 1 2-3.4-2-1.5a7 7 0 0 0 .1-1z" />
    </>
  ),
  signout: <path d="M10 4H5v16h5M14 8l4 4-4 4M8 12h10" />,
  eye: (
    <>
      <path d="M2.5 12S6 6 12 6s9.5 6 9.5 6-3.5 6-9.5 6S2.5 12 2.5 12Z" />
      <circle cx="12" cy="12" r="3" />
    </>
  ),
  eyeOff: (
    <>
      <path d="m3 3 18 18" />
      <path d="M10.6 6.2A10.7 10.7 0 0 1 12 6c6 0 9.5 6 9.5 6a17 17 0 0 1-3.1 3.8" />
      <path d="M6.2 7.4A17.6 17.6 0 0 0 2.5 12s3.5 6 9.5 6c1.4 0 2.7-.3 3.9-.8" />
      <path d="M9.9 9.9a3 3 0 0 0 4.2 4.2" />
    </>
  ),
  spark: <path d="m12 3 1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8z" />,
};

export function Icon({
  name,
  size = 20,
  style,
}: {
  name: IconName;
  size?: number;
  style?: CSSProperties;
}) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth="1.8"
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
      style={style}
    >
      {paths[name]}
    </svg>
  );
}

export function TopBar({
  onChat,
  pendingChat,
}: {
  onChat: () => void;
  pendingChat: boolean;
}) {
  const { currentMember, profileName, theme } = useApp();
  return (
    <header className="topbar">
      <div className="brand">
        <span className="brand-mark">M</span>
        <span>MONEYFLO</span>
      </div>
      <div className="top-actions">
        <button className="icon-button" onClick={onChat} aria-label={copy(theme, 'Money Chat', 'The Wire')}>
          <Icon name="chat" size={18} />
          {pendingChat ? <span className="badge-dot" /> : null}
        </button>
        <div className="avatar" title={profileName}>
          {(currentMember?.displayName ?? 'M').slice(0, 1).toUpperCase()}
        </div>
      </div>
    </header>
  );
}

export function TabBar({
  active,
  onChange,
}: {
  active: string;
  onChange: (tab: string) => void;
}) {
  const { theme } = useApp();
  const tabs = [
    { id: 'home', icon: 'home' as const, label: copy(theme, 'Home', 'The Block') },
    { id: 'moves', icon: 'moves' as const, label: copy(theme, 'Moves', 'Moves') },
    { id: 'budgets', icon: 'budgets' as const, label: 'Budgets' },
    { id: 'empire', icon: 'empire' as const, label: copy(theme, 'Glow-Up', 'The Empire') },
    { id: 'more', icon: 'more' as const, label: 'More' },
  ];
  return (
    <nav className="tabbar">
      {tabs.map((tab) => (
        <button
          key={tab.id}
          className={`tab ${active === tab.id ? 'active' : ''}`}
          onClick={() => onChange(tab.id)}
        >
          <Icon name={tab.icon} size={21} />
          <span>{tab.label}</span>
        </button>
      ))}
    </nav>
  );
}

export function ScopeSwitch() {
  const { profileScope, setProfileScope, theme } = useApp();
  const options: { id: ProfileScope; label: string }[] = [
    { id: 'me', label: 'Me' },
    { id: 'partner', label: 'Partner' },
    { id: 'household', label: copy(theme, 'Household', 'Household') },
  ];
  return (
    <div className="scope-switch">
      {options.map((option) => (
        <button
          key={option.id}
          className={profileScope === option.id ? 'active' : ''}
          onClick={() => setProfileScope(option.id)}
        >
          {option.label}
        </button>
      ))}
    </div>
  );
}

export function Modal({
  title,
  onClose,
  children,
}: {
  title: string;
  onClose: () => void;
  children: ReactNode;
}) {
  return createPortal(
    <div className="modal-backdrop" onClick={onClose} role="presentation">
      <div className="modal" onClick={(event) => event.stopPropagation()}>
        <div className="modal-head">
          <h2>{title}</h2>
          <button className="icon-button ghost" onClick={onClose} aria-label="Close">
            <Icon name="close" size={18} />
          </button>
        </div>
        {children}
      </div>
    </div>,
    document.body
  );
}

export function Field({
  label,
  children,
}: {
  label: string;
  children: ReactNode;
}) {
  return (
    <div className="field">
      <label>{label}</label>
      {children}
    </div>
  );
}

export function PasswordField({
  label,
  value,
  onChange,
  autoComplete,
  placeholder = 'At least 6 characters',
  minLength = 6,
  required = true,
}: {
  label: string;
  value: string;
  onChange: (value: string) => void;
  autoComplete?: string;
  placeholder?: string;
  minLength?: number;
  required?: boolean;
}) {
  const [visible, setVisible] = useState(false);
  return (
    <div className="field">
      <label>{label}</label>
      <div className="password-wrap">
        <input
          type={visible ? 'text' : 'password'}
          autoComplete={autoComplete}
          value={value}
          onChange={(event) => onChange(event.target.value)}
          placeholder={placeholder}
          required={required}
          minLength={minLength}
        />
        <button
          type="button"
          className="password-eye"
          onClick={() => setVisible((current) => !current)}
          aria-label={visible ? 'Hide password' : 'Show password'}
          title={visible ? 'Hide password' : 'Show password'}
        >
          <Icon name={visible ? 'eyeOff' : 'eye'} size={17} />
        </button>
      </div>
    </div>
  );
}

export function Segmented<T extends string>({
  value,
  options,
  onChange,
}: {
  value: T;
  options: { value: T; label: string }[];
  onChange: (value: T) => void;
}) {
  return (
    <div className="segmented">
      {options.map((option) => (
        <button
          key={option.value}
          className={value === option.value ? 'active' : ''}
          onClick={() => onChange(option.value)}
          type="button"
        >
          {option.label}
        </button>
      ))}
    </div>
  );
}

export function Progress({
  value,
  danger = false,
}: {
  value: number;
  danger?: boolean;
}) {
  return (
    <div className={`progress ${danger ? 'danger' : ''}`}>
      <span style={{ width: `${Math.min(Math.max(value, 0), 1) * 100}%` }} />
    </div>
  );
}

export function EmptyState({
  icon = 'spark',
  title,
  body,
  action,
}: {
  icon?: IconName;
  title: string;
  body?: string;
  action?: ReactNode;
}) {
  return (
    <div className="empty">
      <div className="empty-icon">
        <Icon name={icon} size={25} />
      </div>
      <strong style={{ color: 'var(--text)', fontSize: 14 }}>{title}</strong>
      {body ? <div style={{ marginTop: 5 }}>{body}</div> : null}
      {action ? <div style={{ marginTop: 14 }}>{action}</div> : null}
    </div>
  );
}

export function ThemeOptions({
  value,
  onChange,
}: {
  value: ThemeID;
  onChange: (theme: ThemeID) => void;
}) {
  return (
    <div className="theme-options">
      {(['blush', 'neonSyndicate'] as ThemeID[]).map((theme) => (
        <button
          key={theme}
          type="button"
          className={`theme-option ${value === theme ? 'selected' : ''}`}
          onClick={() => onChange(theme)}
        >
          <span
            className="theme-swatch"
            style={{ backgroundImage: `url('${themeBackground(theme)}')` }}
          />
          <span>
            <strong>{themeLabel[theme].name}</strong>
            <span>{themeLabel[theme].tagline}</span>
          </span>
        </button>
      ))}
    </div>
  );
}

export function Amount({
  minor,
  currency,
  className = '',
}: {
  minor: number;
  currency: Parameters<typeof formatMoney>[1];
  className?: string;
}) {
  return <span className={className}>{formatMoney(minor, currency)}</span>;
}

export function categoryLabel(name: string, emoji: string) {
  return `${emoji} ${name}`;
}
