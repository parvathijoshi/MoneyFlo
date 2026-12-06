import { initializeApp } from 'firebase/app';
import {
  browserLocalPersistence,
  getAuth,
  setPersistence,
} from 'firebase/auth';
import {
  initializeFirestore,
  persistentLocalCache,
  persistentMultipleTabManager,
} from 'firebase/firestore';

const firebaseConfig = {
  apiKey: 'AIzaSyBNxusJ60bAyL0rXvx-AotjJEe6wXjR_7U',
  authDomain: 'moneyflo-household.firebaseapp.com',
  projectId: 'moneyflo-household',
  storageBucket: 'moneyflo-household.firebasestorage.app',
  messagingSenderId: '64902113893',
  appId: '1:64902113893:web:aea6503a73040a6ab6348c',
};

export const firebaseApp = initializeApp(firebaseConfig);
export const auth = getAuth(firebaseApp);

void setPersistence(auth, browserLocalPersistence).catch(() => undefined);

export const db = initializeFirestore(firebaseApp, {
  localCache: persistentLocalCache({
    tabManager: persistentMultipleTabManager(),
  }),
});
