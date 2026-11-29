// イベントの詳細: 直して、公開する・外す・確認待ちに戻す。
import { useEffect, useState, type FormEvent } from 'react';
import { call, errorText } from '../api.ts';
import { dateTime, genres, parseDates, statuses } from '../format.ts';
import type { EventDetail, QueueEvent, Status } from '../types.ts';
import { ExternalLink, go, Loading, Period, takeFlash, setFlash, useCall } from '../ui.tsx';

type Draft = {
  title: string;
  genre: string;
  venueName: string;
  startsOn: string;
  endsOn: string;
  closedDates: string;
  hoursText: string;
  priceText: string;
  priceYen: string;
  requiresReservation: 'true' | 'false' | 'unknown';
  ticketUrl: string;
  sourceUrl: string;
};

function draftOf(e: EventDetail): Draft {
  return {
    title: e.title,
    genre: e.genre,
    venueName: e.venueName,
    startsOn: e.startsOn,
    endsOn: e.endsOn,
    closedDates: e.closedDates.join(' '),
    hoursText: e.hoursText ?? '',
    priceText: e.priceText ?? '',
    priceYen: e.priceYen === null ? '' : String(e.priceYen),
    requiresReservation: e.requiresReservation === null ? 'unknown' : e.requiresReservation ? 'true' : 'false',
    ticketUrl: e.ticketUrl ?? '',
    sourceUrl: e.sourceUrl ?? '',
  };
}

export function EventPage({ id, fromQueue }: { id: string; fromQueue: boolean }) {
  const loaded = useCall<EventDetail>('event', { id }, [id]);
  return (
    <Loading loaded={loaded}>
      {(event) => <EventForm key={event.id + (event.reviewedAt ?? '')} event={event} fromQueue={fromQueue} onSaved={loaded.reload} />}
    </Loading>
  );
}

function EventForm({ event, fromQueue, onSaved }: { event: EventDetail; fromQueue: boolean; onSaved: () => void }) {
  const [d, setD] = useState<Draft>(() => draftOf(event));
  const [checked, setChecked] = useState(false);
  const [busy, setBusy] = useState(false);
  // 前のイベントを保存して移ってきたときは、その知らせを出す
  const [message, setMessage] = useState<{ kind: 'done' | 'error'; text: string } | null>(null);
  useEffect(() => {
    const text = takeFlash();
    if (text) setMessage({ kind: 'done', text });
  }, []);
  const [next, setNext] = useState<QueueEvent | null>(null);
  const set = <K extends keyof Draft>(k: K, v: Draft[K]) => {
    setD((x) => ({ ...x, [k]: v }));
    // 値を変えたら、公式ページと見比べ直す
    setChecked(false);
  };

  useEffect(() => {
    if (!fromQueue) return;
    call<QueueEvent[]>('reviewQueue').then(
      (queue) => {
        const at = queue.findIndex((q) => q.id === event.id);
        setNext(queue[at + 1] ?? queue.find((q) => q.id !== event.id) ?? null);
      },
      () => setNext(null),
    );
  }, [event.id, fromQueue]);

  const closed = parseDates(d.closedDates);
  const save = async (status: Status, e?: FormEvent) => {
    e?.preventDefault();
    if (closed.invalid.length > 0) {
      setMessage({ kind: 'error', text: `休館日は YYYY-MM-DD の形で入れてください(${closed.invalid.join('、')})。` });
      return;
    }
    setBusy(true);
    setMessage(null);
    try {
      await call('reviewEvent', {
        id: event.id,
        status,
        changes: {
          title: d.title,
          genre: d.genre,
          venueName: d.venueName,
          startsOn: d.startsOn,
          endsOn: d.endsOn,
          closedDates: closed.dates,
          hoursText: d.hoursText,
          priceText: d.priceText,
          priceYen: d.priceYen === '' ? null : Number(d.priceYen),
          requiresReservation: d.requiresReservation === 'unknown' ? null : d.requiresReservation === 'true',
          ticketUrl: d.ticketUrl,
          sourceUrl: d.sourceUrl,
        },
      });
      const done = status === 'published' ? `「${d.title}」を公開しました` : status === 'rejected' ? `「${d.title}」を外しました` : '確認待ちに戻しました';
      // 確認待ちから開いたときは、残りの確認待ちを読み直して次へ移る (先に読んだ候補は古いかもしれない)
      const following = fromQueue ? (await call<QueueEvent[]>('reviewQueue')).find((q) => q.id !== event.id) : undefined;
      if (following) {
        setFlash(done);
        go(`/events/${encodeURIComponent(following.id)}/queue`);
      } else {
        setMessage({ kind: 'done', text: fromQueue ? `${done}。確認待ちは残っていません` : done });
        onSaved();
      }
    } catch (err) {
      setMessage({ kind: 'error', text: errorText(err) });
    } finally {
      setBusy(false);
    }
  };

  const reservation = d.requiresReservation === 'unknown' ? '分からない' : d.requiresReservation === 'true' ? '必要' : '不要';
  return (
    <div className="detail">
      <div className="page-head">
        <h1 tabIndex={-1}>{event.title}</h1>
        <a href={fromQueue ? '#/' : '#/events'}>一覧に戻る</a>
      </div>
      {message && <p role={message.kind === 'error' ? 'alert' : 'status'} className={`notice ${message.kind}`}>{message.text}</p>}
      <div className="meta">
        <span>状態 {event.cancelledAt ? '中止' : statuses[event.status]}</span>
        <span><Period from={event.startsOn} to={event.endsOn} /></span>
        <span>{event.source ? `巡回先 ${event.source.name}` : '巡回先なし(運営が登録)'}</span>
        <span>巡回で最後に見つけた日時 {dateTime(event.lastSeenAt)}</span>
        <span>確認した日時 {dateTime(event.reviewedAt)}</span>
      </div>
      <form className="stack" onSubmit={(e) => void save('published', e)}>
        <div className="fields">
          <label>タイトル<input required maxLength={200} value={d.title} onChange={(e) => set('title', e.target.value)} /></label>
          <label>
            ジャンル
            <select value={d.genre} onChange={(e) => set('genre', e.target.value)}>
              {Object.entries(genres).map(([v, label]) => <option key={v} value={v}>{label}</option>)}
            </select>
          </label>
          <label>会場名<input required maxLength={200} value={d.venueName} onChange={(e) => set('venueName', e.target.value)} /></label>
          <label>始まりの日<input type="date" required value={d.startsOn} onChange={(e) => set('startsOn', e.target.value)} /></label>
          <label>終わりの日<input type="date" required min={d.startsOn} value={d.endsOn} onChange={(e) => set('endsOn', e.target.value)} /></label>
          <label>休館日(日付を空白か読点で区切る。例: 2026-12-07 2026-12-14)<input value={d.closedDates} onChange={(e) => set('closedDates', e.target.value)} /></label>
          <label>時間の表記<input maxLength={500} value={d.hoursText} onChange={(e) => set('hoursText', e.target.value)} /></label>
          <label>料金の表記<input maxLength={500} value={d.priceText} onChange={(e) => set('priceText', e.target.value)} /></label>
          <label>料金(大人 1 人の目安、円)<input type="number" min={0} step={1} value={d.priceYen} onChange={(e) => set('priceYen', e.target.value)} /></label>
          <label>
            予約
            <select value={d.requiresReservation} onChange={(e) => set('requiresReservation', e.target.value as Draft['requiresReservation'])}>
              <option value="true">必要</option>
              <option value="false">不要</option>
              <option value="unknown">分からない</option>
            </select>
          </label>
          <label>チケットの URL<input type="url" value={d.ticketUrl} onChange={(e) => set('ticketUrl', e.target.value)} /></label>
          <label>公式ページの URL<input type="url" required value={d.sourceUrl} onChange={(e) => set('sourceUrl', e.target.value)} /></label>
        </div>

        <div className="publish-check">
          <p><strong>公開の前に、公式ページで確かめる</strong></p>
          <p><ExternalLink href={d.sourceUrl}>公式ページを開く</ExternalLink></p>
          <p>会期 {d.startsOn === d.endsOn ? d.startsOn : `${d.startsOn}から${d.endsOn}`}</p>
          <p>休館日 {closed.dates.length ? closed.dates.join('、') : '記録なし'}</p>
          <p>予約 {reservation}</p>
          <p>料金 {d.priceText || '表記なし'}{d.priceYen !== '' ? `(大人 1 人の目安 ${d.priceYen}円)` : ''}</p>
          <label className="check">
            <input type="checkbox" checked={checked} onChange={(e) => setChecked(e.target.checked)} />
            公式ページで会期と休館日を確かめた
          </label>
        </div>

        <div className="actions">
          <button type="submit" className="primary" disabled={!checked || busy}>公開</button>
          <button type="button" className="secondary" disabled={busy} onClick={() => void save('rejected')}>外す</button>
          {event.status !== 'pending' && (
            <button type="button" className="secondary" disabled={busy} onClick={() => void save('pending')}>確認待ちに戻す</button>
          )}
        </div>
      </form>
      {fromQueue && next && <p className="section"><a href={`#/events/${encodeURIComponent(next.id)}/queue`}>次の確認待ちを見る</a></p>}
      <details>
        <summary>AI の取り出しの結果(根拠の原文)</summary>
        <pre className="json">{JSON.stringify(event.extracted, null, 2)}</pre>
      </details>
    </div>
  );
}
