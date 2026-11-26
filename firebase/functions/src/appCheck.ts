// App Check (本物のアプリからの呼び出しかを確かめる) を、呼び出し可能な関数で求めるか。docs/security.md の「App Check」。
// 値は firebase/functions/.env の ENFORCE_APP_CHECK。アプリの App Check がコンソールで通ることを確かめてから true にする
// (先に true にすると、登録していない端末やデバッグ版からの呼び出しが、すべて断られる)。
import { defineBoolean } from 'firebase-functions/params';

export const enforceAppCheck = defineBoolean('ENFORCE_APP_CHECK', {
  default: false,
  description: '呼び出し可能な関数で App Check のトークンを求めるか',
});
