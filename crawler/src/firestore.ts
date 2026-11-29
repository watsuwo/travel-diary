// Firestore (Admin SDK) につなぐ。認証情報は GOOGLE_APPLICATION_CREDENTIALS (GitHub Actions は google-github-actions/auth が置く)、
// プロジェクトは FIREBASE_PROJECT_ID。FIRESTORE_EMULATOR_HOST があればエミュレーターにつなぐ (テスト)。
import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';

export function firestore(): Firestore {
  if (getApps().length === 0) {
    const projectId = process.env['FIREBASE_PROJECT_ID'] || process.env['GCLOUD_PROJECT'];
    initializeApp(projectId ? { projectId } : {});
  }
  return getFirestore();
}
