// 管理画面の外枠: ログイン、運営か、画面の切り替え。
import { GoogleAuthProvider, onAuthStateChanged, signInWithEmailAndPassword, signInWithPopup, signOut, type User } from 'firebase/auth';
import { useEffect, useState } from 'react';
import { call, errorText } from './api.ts';
import { auth, usesEmulator } from './firebase.ts';
import { CrawlsPage } from './pages/Crawls.tsx';
import { EventPage } from './pages/Event.tsx';
import { EventsPage } from './pages/Events.tsx';
import { MetricsPage } from './pages/Metrics.tsx';
import { QueuePage } from './pages/Queue.tsx';
import { SourcePage } from './pages/Source.tsx';
import { SourcesPage } from './pages/Sources.tsx';
import { useRoute } from './ui.tsx';

const LINKS: [string, string][] = [
  ['', '確認待ち'],
  ['events', 'イベント'],
  ['sources', '巡回先'],
  ['crawls', '巡回の記録'],
  ['metrics', '数字'],
];

/** エミュレーターの、運営のテスト用のアカウント (scripts/seed-emulator.ts が作る)。 */
const TEST_ADMIN = { email: 'ops@example.com', password: 'odekake-admin' };

type Gate = { kind: 'loading' } | { kind: 'signedOut' } | { kind: 'notAdmin'; user: User } | { kind: 'admin'; user: User };

export function App() {
  const [gate, setGate] = useState<Gate>({ kind: 'loading' });
  const [error, setError] = useState<string | null>(null);

  useEffect(
    () =>
      onAuthStateChanged(auth, async (user) => {
        if (!user) return setGate({ kind: 'signedOut' });
        // 運営の印 (カスタムクレーム) は、ログインのときのトークンに入る。画面の出し分けだけに使い、守りは関数が確かめる
        const token = await user.getIdTokenResult();
        setGate(token.claims['admin'] === true ? { kind: 'admin', user } : { kind: 'notAdmin', user });
      }),
    [],
  );

  const signIn = async (how: 'google' | 'test') => {
    setError(null);
    try {
      if (how === 'google') await signInWithPopup(auth, new GoogleAuthProvider());
      else await signInWithEmailAndPassword(auth, TEST_ADMIN.email, TEST_ADMIN.password);
    } catch (e) {
      setError(how === 'test' ? 'テスト用のアカウントがありません。npm run seed:emulator を実行してください。' : errorText(e));
    }
  };

  if (gate.kind === 'loading') return <main className="narrow"><p className="sub">読み込んでいます</p></main>;
  if (gate.kind === 'signedOut') {
    return (
      <main className="narrow">
        <h1>おでかけ 運営</h1>
        <p>運営の Google アカウントでログインしてください。</p>
        {usesEmulator && <p className="sub">エミュレーター(demo-odekake)につないでいます。</p>}
        <div className="actions">
          <button type="button" className="primary" onClick={() => void signIn('google')}>Google でログイン</button>
          {usesEmulator && <button type="button" className="secondary" onClick={() => void signIn('test')}>テスト用の運営でログイン</button>}
        </div>
        {error && <p role="alert" className="notice error">{error}</p>}
      </main>
    );
  }
  if (gate.kind === 'notAdmin') {
    return (
      <main className="narrow">
        <h1>運営のアカウントではありません</h1>
        <p>{gate.user.email} には、管理画面を使う印が付いていません。付けたあとは、ログインし直してください。</p>
        <button type="button" className="secondary" onClick={() => void signOut(auth)}>ログアウト</button>
      </main>
    );
  }
  return <Console email={gate.user.email} />;
}

function Console({ email }: { email: string | null }) {
  const route = useRoute();
  const [page, id, sub] = route;
  // 関数の側でも運営かを確かめる (印が外されていたら、ここで分かる)
  const [denied, setDenied] = useState<string | null>(null);
  useEffect(() => {
    call('whoami').catch((e: unknown) => setDenied(errorText(e)));
  }, []);

  let body;
  if (page === 'events' && id) body = <EventPage id={id} fromQueue={sub === 'queue'} />;
  else if (page === 'events') body = <EventsPage />;
  else if (page === 'sources' && id) body = <SourcePage id={id} />;
  else if (page === 'sources') body = <SourcesPage />;
  else if (page === 'crawls') body = <CrawlsPage />;
  else if (page === 'metrics') body = <MetricsPage />;
  else body = <QueuePage />;

  return (
    <div className="shell">
      <header className="masthead">
        <a className="brand" href="#/">おでかけ 運営</a>
        <div className="identity">
          <span className="sub">{email}</span>
          <button type="button" className="text" onClick={() => void signOut(auth)}>ログアウト</button>
        </div>
      </header>
      <nav className="navigation" aria-label="管理画面">
        {LINKS.map(([href, label]) => (
          <a key={href} href={`#/${href}`} aria-current={(page ?? '') === href ? 'page' : undefined}>{label}</a>
        ))}
      </nav>
      <main>{denied ? <p role="alert" className="notice error">{denied}</p> : body}</main>
    </div>
  );
}
