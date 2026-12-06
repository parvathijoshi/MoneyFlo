import { useEffect, useMemo, useRef, useState } from 'react';
import { Icon } from '../components';
import { getChatImage } from '../chatImages';
import { useApp } from '../store';
import { copy } from '../theme';
import { formatMoney } from '../money';
import type { ChatMessage, EntryType } from '../types';

export function ChatScreen({ onBack }: { onBack: () => void }) {
  const {
    theme,
    allChatMessages,
    accounts,
    categories,
    sendChatMessage,
    sendChatReceipt,
    confirmChatAction,
    dismissChatAction,
    deleteChatMessage,
    clearChat,
    loadOlderChatMessages,
    chatDefaultAccountId,
    displayAmount,
    displayCurrency,
  } = useApp();
  const [text, setText] = useState('');
  const [busy, setBusy] = useState(false);
  const [ocrBusy, setOcrBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [showClear, setShowClear] = useState(false);
  const listRef = useRef<HTMLDivElement>(null);
  const cameraRef = useRef<HTMLInputElement>(null);
  const libraryRef = useRef<HTMLInputElement>(null);

  const scrollToBottom = () => {
    const element = listRef.current;
    if (element) element.scrollTop = element.scrollHeight;
  };

  useEffect(() => {
    scrollToBottom();
  }, [allChatMessages.length, ocrBusy]);

  const pendingCount = allChatMessages.filter((message) => message.actionStatus === 'pending').length;

  const send = async () => {
    const outgoing = text.trim();
    if (!outgoing) return;
    setText('');
    setBusy(true);
    setError(null);
    try {
      await sendChatMessage(outgoing);
    } catch (sendError) {
      setError(sendError instanceof Error ? sendError.message : 'Could not send that message.');
    } finally {
      setBusy(false);
    }
  };

  const handleFile = async (file: File | undefined) => {
    if (!file) return;
    setOcrBusy(true);
    setError(null);
    try {
      const dataUrl = await fileToDataUrl(file);
      const resized = await resizeImage(dataUrl);
      await sendChatReceipt(resized);
    } catch (receiptError) {
      setError(receiptError instanceof Error ? receiptError.message : 'Could not read that receipt.');
    } finally {
      setOcrBusy(false);
      if (cameraRef.current) cameraRef.current.value = '';
      if (libraryRef.current) libraryRef.current.value = '';
    }
  };

  return (
    <div className="chat-shell">
      <div className="section-head" style={{ marginTop: 14, paddingTop: 'env(safe-area-inset-top)' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
          <button className="icon-button ghost" onClick={onBack} aria-label="Back">
            <Icon name="chevron" size={18} />
          </button>
          <div>
            <div className="eyebrow">PRIVATE</div>
            <h2 style={{ margin: '3px 0 0', fontSize: 22 }}>{copy(theme, 'Money Chat', 'The Wire')}</h2>
          </div>
        </div>
        <button className="icon-button ghost" onClick={() => setShowClear(true)} aria-label="Clear chat" style={{ color: 'var(--expense)' }}>
          <Icon name="trash" size={17} />
        </button>
      </div>

      <div className="chat-list" ref={listRef}>
        {allChatMessages.length === 0 ? (
          <div className="empty">
            <div className="empty-icon"><Icon name="chat" size={24} /></div>
            <strong style={{ color: 'var(--text)' }}>Start the money talk</strong>
            <div style={{ marginTop: 5 }}>
              {copy(theme, 'Send a note, snap a receipt, and log it in one tap.', 'Send a note, snap a receipt, and put it on the books.')}
            </div>
          </div>
        ) : (
          <>
            <button className="link-button" onClick={() => void loadOlderChatMessages()} style={{ alignSelf: 'center', marginBottom: 6 }}>
              Load older messages
            </button>
            {allChatMessages.map((message) => (
              <ChatMessageView
                key={message.id}
                message={message}
                onDelete={() => void deleteChatMessage(message.id)}
                onDismiss={() => void dismissChatAction(message.id)}
                onConfirm={(input) => confirmChatAction({ ...input, messageId: message.id })}
                accounts={accounts}
                categories={categories}
                defaultAccountId={chatDefaultAccountId}
                theme={theme}
                onMediaLoad={scrollToBottom}
              />
            ))}
          </>
        )}
      </div>

      {error ? <div className="error-banner">{error}</div> : null}
      {pendingCount > 0 ? (
        <div className="tiny muted" style={{ padding: '4px 0' }}>
          {pendingCount} card{pendingCount === 1 ? '' : 's'} waiting for your confirmation.
        </div>
      ) : null}

      <div className="chat-composer">
        <div className="chips">
          <button className="chip" onClick={() => setText(copy(theme, 'Spent ', 'Spent '))}>Log expense</button>
          <button className="chip" onClick={() => setText('Earned ')}>Log income</button>
          <button className="chip" onClick={() => cameraRef.current?.click()} disabled={ocrBusy}>Camera</button>
          <button className="chip" onClick={() => libraryRef.current?.click()} disabled={ocrBusy}>Receipt</button>
          {ocrBusy ? <span className="tiny muted" style={{ alignSelf: 'center' }}><span className="spinner" />Reading receipt…</span> : null}
        </div>
        <div className="chat-composer-row">
          <input
            ref={cameraRef}
            type="file"
            accept="image/*"
            capture="environment"
            hidden
            onChange={(event) => void handleFile(event.target.files?.[0])}
          />
          <input
            ref={libraryRef}
            type="file"
            accept="image/*"
            hidden
            onChange={(event) => void handleFile(event.target.files?.[0])}
          />
          <input
            className="chat-input"
            value={text}
            onChange={(event) => setText(event.target.value)}
            onKeyDown={(event) => {
              if (event.key === 'Enter' && !event.shiftKey) {
                event.preventDefault();
                void send();
              }
            }}
            placeholder={copy(theme, 'Send a money note…', 'Send it…')}
          />
          <button className="chat-send" onClick={() => void send()} disabled={busy || !text.trim()} aria-label="Send">
            <Icon name="send" size={18} />
          </button>
        </div>
      </div>

      {showClear ? (
        <div className="modal-backdrop" onClick={() => setShowClear(false)}>
          <div className="modal" onClick={(event) => event.stopPropagation()}>
            <div className="modal-head"><h2>Clear chat?</h2></div>
            <p className="small muted">Messages and local receipts in this chat are removed. Logged transactions stay in the ledger.</p>
            <div className="chat-actions">
              <button className="secondary-button" onClick={() => setShowClear(false)}>Cancel</button>
              <button
                className="danger-button"
                onClick={async () => {
                  setShowClear(false);
                  await clearChat();
                }}
              >
                Clear chat
              </button>
            </div>
          </div>
        </div>
      ) : null}
    </div>
  );
}

function ChatMessageView({
  message,
  onDelete,
  onDismiss,
  onConfirm,
  accounts,
  categories,
  defaultAccountId,
  theme,
  onMediaLoad,
}: {
  message: ChatMessage;
  onDelete: () => void;
  onDismiss: () => void;
  onConfirm: (input: {
    type: EntryType;
    amountMinor: number;
    accountId: string;
    categoryId: string;
    date: Date;
    description: string;
  }) => Promise<void>;
  accounts: ReturnType<typeof useApp>['accounts'];
  categories: ReturnType<typeof useApp>['categories'];
  defaultAccountId: string | null;
  theme: ReturnType<typeof useApp>['theme'];
  onMediaLoad?: () => void;
}) {
  const [image, setImage] = useState<string | null>(null);
  useEffect(() => {
    if (message.kind !== 'receipt') return;
    void getChatImage(message.receiptFilename).then(setImage);
  }, [message.kind, message.receiptFilename]);

  return (
    <>
      <div className="chat-bubble">
        {image ? <img src={image} alt="Receipt" onLoad={onMediaLoad} /> : message.kind === 'receipt' ? <div className="receipt-note">Receipt saved on the device that added it.</div> : null}
        {message.text}
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 10 }}>
          <span className="chat-time">{message.createdAt.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}</span>
          <button className="link-button" style={{ color: 'var(--tertiary)', fontSize: 10 }} onClick={onDelete}>Delete</button>
        </div>
      </div>
      {message.draft && message.actionStatus === 'pending' ? (
        <ChatActionCard
          message={message}
          accounts={accounts}
          categories={categories}
          defaultAccountId={defaultAccountId}
          onDismiss={onDismiss}
          onConfirm={onConfirm}
          theme={theme}
        />
      ) : message.actionStatus === 'confirmed' && message.draft ? (
        <div className="tiny" style={{ alignSelf: 'flex-end', color: 'var(--income)' }}>
          Logged {formatMoney(
            message.draft.amountMinor,
            accounts.find((account) => account.id === message.draft?.accountId)?.currency ?? 'CAD'
          )}
        </div>
      ) : null}
    </>
  );
}

function ChatActionCard({
  message,
  accounts,
  categories,
  defaultAccountId,
  onDismiss,
  onConfirm,
  theme,
}: {
  message: ChatMessage;
  accounts: ReturnType<typeof useApp>['accounts'];
  categories: ReturnType<typeof useApp>['categories'];
  defaultAccountId: string | null;
  onDismiss: () => void;
  onConfirm: (input: {
    type: EntryType;
    amountMinor: number;
    accountId: string;
    categoryId: string;
    date: Date;
    description: string;
  }) => Promise<void>;
  theme: ReturnType<typeof useApp>['theme'];
}) {
  const draft = message.draft!;
  const [type, setType] = useState<EntryType>(draft.type);
  const [amount, setAmount] = useState(draft.amountMinor > 0 ? String(draft.amountMinor / 100) : '');
  const [accountId, setAccountId] = useState(draft.accountId || defaultAccountId || accounts[0]?.id || '');
  const [categoryId, setCategoryId] = useState(draft.categoryId);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const availableCategories = useMemo(
    () => categories.filter((category) => category.type === type && category.active),
    [categories, type]
  );
  const selectedAccount = accounts.find((account) => account.id === accountId);

  useEffect(() => {
    if (!availableCategories.some((category) => category.id === categoryId)) {
      setCategoryId(availableCategories[0]?.id ?? '');
    }
  }, [availableCategories, categoryId]);

  const submit = async () => {
    setError(null);
    setBusy(true);
    try {
      const value = Number.parseFloat(amount);
      if (!Number.isFinite(value) || value <= 0) throw new Error('Enter an amount greater than zero.');
      await onConfirm({
        type,
        amountMinor: Math.round(value * 100),
        accountId,
        categoryId,
        date: draft.date,
        description: draft.description,
      });
    } catch (submitError) {
      setError(submitError instanceof Error ? submitError.message : 'Could not log this.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="chat-card">
      <div className="chat-card-head">
        <span>{copy(theme, 'Log this?', 'Log it?')}</span>
        <span className="tiny muted">{message.kind === 'receipt' ? 'Receipt' : 'Message'}</span>
      </div>
      <div className="segmented" style={{ marginBottom: 9 }}>
        <button className={type === 'expense' ? 'active' : ''} onClick={() => setType('expense')}>Expense</button>
        <button className={type === 'income' ? 'active' : ''} onClick={() => setType('income')}>Income</button>
      </div>
      <div className="field-row">
        <input
          style={{ border: '1px solid var(--border)', borderRadius: 12, padding: '10px 11px', background: 'var(--card-alt)' }}
          type="number"
          inputMode="decimal"
          step="0.01"
          placeholder="Amount"
          value={amount}
          onChange={(event) => setAmount(event.target.value)}
        />
        <select
          style={{ border: '1px solid var(--border)', borderRadius: 12, padding: '10px 11px', background: 'var(--card-alt)' }}
          value={accountId}
          onChange={(event) => setAccountId(event.target.value)}
        >
          {accounts.map((account) => (
            <option key={account.id} value={account.id}>{account.name}</option>
          ))}
        </select>
      </div>
      <select
        style={{ width: '100%', marginTop: 8, border: '1px solid var(--border)', borderRadius: 12, padding: '10px 11px', background: 'var(--card-alt)' }}
        value={categoryId}
        onChange={(event) => setCategoryId(event.target.value)}
      >
        {availableCategories.map((category) => (
          <option key={category.id} value={category.id}>{category.emoji ?? '🏷️'} {category.name}</option>
        ))}
      </select>
      <div className="tiny muted" style={{ marginTop: 8 }}>
        {selectedAccount ? `Amount is in ${selectedAccount.currency} · ${selectedAccount.name}` : 'Choose an account for this move.'}
      </div>
      {error ? <div className="error-banner">{error}</div> : null}
      {accounts.length === 0 ? <div className="tiny" style={{ color: 'var(--warning)', marginTop: 8 }}>Add a stash first from More → Stashes.</div> : null}
      <div className="chat-actions">
        <button className="secondary-button" onClick={onDismiss}>Pass</button>
        <button className="primary-button" onClick={() => void submit()} disabled={busy || accounts.length === 0 || !categoryId || !amount}>
          {busy ? <span className="spinner" /> : null}
          {copy(theme, 'Confirm', 'Log it')}
        </button>
      </div>
    </div>
  );
}

function fileToDataUrl(file: File): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result));
    reader.onerror = () => reject(new Error('Could not read that image.'));
    reader.readAsDataURL(file);
  });
}

function resizeImage(dataUrl: string): Promise<string> {
  return new Promise((resolve) => {
    const image = new Image();
    image.onload = () => {
      const max = 1600;
      const scale = Math.min(1, max / Math.max(image.width, image.height));
      const canvas = document.createElement('canvas');
      canvas.width = Math.round(image.width * scale);
      canvas.height = Math.round(image.height * scale);
      const context = canvas.getContext('2d');
      if (!context) {
        resolve(dataUrl);
        return;
      }
      context.drawImage(image, 0, 0, canvas.width, canvas.height);
      resolve(canvas.toDataURL('image/jpeg', 0.72));
    };
    image.onerror = () => resolve(dataUrl);
    image.src = dataUrl;
  });
}
