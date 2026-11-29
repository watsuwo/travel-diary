// 巡回先の編集・巡回の開始と停止・掲載の停止。
import { useState, type FormEvent } from 'react';
import { call, errorText } from '../api.ts';
import { dateTime } from '../format.ts';
import type { Source } from '../types.ts';
import { ExternalLink, Loading, useCall } from '../ui.tsx';

export function SourcePage({ id }: { id: string }) {
  const loaded = useCall<Source[]>('sources', {}, [id]);
  return (
    <Loading loaded={loaded}>
      {(sources) => {
        const source = sources.find((s) => s.id === id);
        if (!source) return <p className="empty">巡回先が見つかりません。<a href="#/sources">巡回先の一覧に戻る</a></p>;
        return <SourceForm key={JSON.stringify(source)} source={source} onSaved={loaded.reload} />;
      }}
    </Loading>
  );
}

function SourceForm({ source, onSaved }: { source: Source; onSaved: () => void }) {
  const [d, setD] = useState({
    name: source.name,
    url: source.url,
    needsBrowser: source.needsBrowser,
    detailLinkSelector: source.detailLinkSelector ?? '',
    autoPublish: source.autoPublish,
    termsCheckedOn: source.termsCheckedOn ?? '',
  });
  const [busy, setBusy] = useState(false);
  const [confirmTakeDown, setConfirmTakeDown] = useState(false);
  const [message, setMessage] = useState<{ kind: 'done' | 'error'; text: string } | null>(null);

  const run = async (f: () => Promise<string>) => {
    setBusy(true);
    setMessage(null);
    try {
      setMessage({ kind: 'done', text: await f() });
      onSaved();
    } catch (e) {
      setMessage({ kind: 'error', text: errorText(e) });
    } finally {
      setBusy(false);
    }
  };
  const save = (e: FormEvent) => {
    e.preventDefault();
    void run(async () => {
      await call('saveSource', { id: source.id, ...d });
      return '保存しました';
    });
  };

  return (
    <div className="detail">
      <div className="page-head">
        <h1>{source.name}</h1>
        <a href="#/sources">一覧に戻る</a>
      </div>
      {message && <p role={message.kind === 'error' ? 'alert' : 'status'} className={`notice ${message.kind}`}>{message.text}</p>}
      <div className="meta">
        <span>{source.isActive ? '巡回中' : '止めている'}</span>
        <span>最後に巡回した日時 {dateTime(source.lastCrawledAt)}</span>
        <span>最後に取れた日時 {dateTime(source.lastSuccessAt)}</span>
        <span>続けて失敗した回数 {source.consecutiveFailures}</span>
        <span>前回のイベントの数 {source.lastEventCount ?? 'まだない'}</span>
      </div>

      <section>
        <h2>巡回</h2>
        {source.isActive ? (
          <button type="button" className="secondary" disabled={busy} onClick={() => void run(async () => (await call('setSourceActive', { id: source.id, active: false }), '巡回を止めました'))}>巡回を停止</button>
        ) : (
          <>
            <p className="sub">利用規約と robots.txt で収集が禁止されていないことを確かめ、下の「規約を確かめた日」を保存してから始めてください。</p>
            <button type="button" className="primary" disabled={busy || !source.termsCheckedOn} onClick={() => void run(async () => (await call('setSourceActive', { id: source.id, active: true }), '巡回を始めました'))}>巡回を開始</button>
          </>
        )}
      </section>

      <form className="stack" onSubmit={save}>
        <h2>設定</h2>
        <div className="fields">
          <label>名前<input required maxLength={200} value={d.name} onChange={(e) => setD({ ...d, name: e.target.value })} /></label>
          <label>一覧ページの URL<input type="url" required value={d.url} onChange={(e) => setD({ ...d, url: e.target.value })} /></label>
          <label>詳細ページへのリンク(CSS セレクター。たどらないなら空)<input maxLength={300} value={d.detailLinkSelector} onChange={(e) => setD({ ...d, detailLinkSelector: e.target.value })} /></label>
          <label>規約を確かめた日<input type="date" value={d.termsCheckedOn} onChange={(e) => setD({ ...d, termsCheckedOn: e.target.value })} /></label>
          <label className="check"><input type="checkbox" checked={d.needsBrowser} onChange={(e) => setD({ ...d, needsBrowser: e.target.checked })} />JavaScript で描画するのでブラウザで開く</label>
          <label className="check"><input type="checkbox" checked={d.autoPublish} onChange={(e) => setD({ ...d, autoPublish: e.target.checked })} />確かめずに公開する(取り出しの精度を確かめた巡回先だけ)</label>
        </div>
        <p><ExternalLink href={source.url}>一覧ページを開く</ExternalLink></p>
        <div className="actions"><button type="submit" className="primary" disabled={busy}>保存</button></div>
      </form>

      <section>
        <h2>掲載の停止</h2>
        <p className="sub">施設から掲載を止めてほしいと言われたときに使います。巡回を止め、この巡回先の終わっていないイベントをすべて外します。外したイベントは週末の案に出なくなります。</p>
        {confirmTakeDown ? (
          <div className="notice">
            <p>「{source.name}」の掲載を止めます。公開中 {source.upcomingEvents}件と確認待ち {source.pendingEvents}件のイベントを外します。外したイベントは、1 件ずつ公開し直すまで戻りません。</p>
            <div className="actions">
              <button type="button" className="danger" disabled={busy} onClick={() => void run(async () => {
                const r = await call<{ rejected: number }>('takeDownSource', { id: source.id });
                setConfirmTakeDown(false);
                return `掲載を止めました(${r.rejected}件を外しました)`;
              })}>掲載を停止</button>
              <button type="button" className="secondary" onClick={() => setConfirmTakeDown(false)}>キャンセル</button>
            </div>
          </div>
        ) : (
          <button type="button" className="secondary" onClick={() => setConfirmTakeDown(true)}>掲載を停止</button>
        )}
      </section>
    </div>
  );
}
