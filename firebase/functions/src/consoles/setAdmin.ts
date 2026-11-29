// 運営のアカウントに、管理画面を使える印 (カスタムクレーム admin) を付ける・外す。手元で運営が流す (docs/consoles.md の「運営を足す」)。
//   node lib/consoles/setAdmin.js --project odekake-techo [--remove] 運営のメールアドレス
// 認証は Application Default Credentials (gcloud auth application-default login)。デプロイはしない (index.ts から出さない)。
import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';

async function main(argv: string[]): Promise<void> {
  const project = argv[argv.indexOf('--project') + 1];
  const remove = argv.includes('--remove');
  const email = argv.filter((a, i) => !a.startsWith('--') && argv[i - 1] !== '--project').pop();
  if (!argv.includes('--project') || !project || !email) {
    throw new Error('使い方: node lib/consoles/setAdmin.js --project <プロジェクト ID> [--remove] <メールアドレス>');
  }
  initializeApp({ projectId: project });
  const auth = getAuth();
  const user = await auth.getUserByEmail(email);
  if (!remove && !user.emailVerified) throw new Error(`${email} のメールアドレスが確かめられていない (Google でログインしたアカウントを使う)`);
  const claims = { ...(user.customClaims ?? {}) };
  if (remove) delete claims.admin;
  else claims.admin = true;
  await auth.setCustomUserClaims(user.uid, claims);
  console.log(`${email}: 運営の印を${remove ? '外した' : '付けた'}。管理画面でログインし直す`);
}

main(process.argv.slice(2)).catch((e: unknown) => {
  console.error(e instanceof Error ? e.message : e);
  process.exit(1);
});
