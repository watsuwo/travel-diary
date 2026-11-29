// Firebase につなぐ。使うのは Authentication と Functions だけ (画面は Firestore を直接読み書きしない。docs/consoles.md)。
// .env.local に設定がなければ、エミュレーター (demo-odekake) につなぐ。
import { initializeApp } from 'firebase/app';
import { connectAuthEmulator, getAuth } from 'firebase/auth';
import { connectFunctionsEmulator, getFunctions } from 'firebase/functions';

const env = import.meta.env;
/** 本番 (や、決めたプロジェクト) につなぐ設定があるか。 */
export const usesEmulator = !env.VITE_FIREBASE_API_KEY;

const app = initializeApp(
  usesEmulator
    ? { apiKey: 'demo-key', projectId: 'demo-odekake', authDomain: 'demo-odekake.firebaseapp.com' }
    : {
        apiKey: env.VITE_FIREBASE_API_KEY,
        authDomain: env.VITE_FIREBASE_AUTH_DOMAIN,
        projectId: env.VITE_FIREBASE_PROJECT_ID,
        appId: env.VITE_FIREBASE_APP_ID,
      },
);

export const auth = getAuth(app);
/** 関数のリージョンは firebase/functions と同じ。 */
export const functions = getFunctions(app, 'asia-northeast1');

if (usesEmulator) {
  connectAuthEmulator(auth, 'http://127.0.0.1:9099', { disableWarnings: true });
  connectFunctionsEmulator(functions, '127.0.0.1', 5001);
}
