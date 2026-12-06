const DB_NAME = 'moneyflo-chat';
const STORE = 'images';
const VERSION = 1;

function openDatabase(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    const request = indexedDB.open(DB_NAME, VERSION);
    request.onupgradeneeded = () => {
      const database = request.result;
      if (!database.objectStoreNames.contains(STORE)) {
        database.createObjectStore(STORE);
      }
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
}

async function withStore<T>(
  mode: IDBTransactionMode,
  run: (store: IDBObjectStore) => IDBRequest<T>
): Promise<T> {
  const database = await openDatabase();
  return new Promise((resolve, reject) => {
    const transaction = database.transaction(STORE, mode);
    const request = run(transaction.objectStore(STORE));
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
    transaction.oncomplete = () => database.close();
  });
}

export async function putChatImage(key: string, dataUrl: string): Promise<void> {
  await withStore('readwrite', (store) => store.put(dataUrl, key));
}

export async function getChatImage(key?: string | null): Promise<string | null> {
  if (!key) return null;
  try {
    const value = await withStore<string | undefined>('readonly', (store) => store.get(key));
    return value ?? null;
  } catch {
    return null;
  }
}

export async function deleteChatImage(key?: string | null): Promise<void> {
  if (!key) return;
  try {
    await withStore('readwrite', (store) => store.delete(key));
  } catch {
    // Ignore local image cleanup failures.
  }
}

export async function clearChatImages(): Promise<void> {
  try {
    await withStore('readwrite', (store) => store.clear());
  } catch {
    // Ignore local image cleanup failures.
  }
}
