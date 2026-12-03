import { useEffect, useState } from 'react';
import { call, errorText } from '../api.ts';
import { statuses } from '../format.ts';
import type { EventPage, EventRow, Status } from '../types.ts';
import { EventList, Loading, useCall } from '../ui.tsx';

export function EventsPage() {
  const [status, setStatus] = useState<Status | ''>('');
  const [query, setQuery] = useState('');
  const [submitted, setSubmitted] = useState('');
  const loaded = useCall<EventPage>('events', { status, query: submitted }, [status, submitted]);
  // 「次の 100 件」で読み足した分。条件を変えたら最初から
  const [more, setMore] = useState<EventRow[]>([]);
  const [next, setNext] = useState<EventPage['next']>(null);
  const [loadingMore, setLoadingMore] = useState(false);
  const [moreError, setMoreError] = useState<string | null>(null);
  useEffect(() => {
    setMore([]);
    setNext(loaded.data?.next ?? null);
    setMoreError(null);
  }, [loaded.data]);

  async function loadMore() {
    if (!next) return;
    setLoadingMore(true);
    setMoreError(null);
    try {
      const page = await call<EventPage>('events', { status, query: submitted, cursor: next });
      setMore((m) => [...m, ...page.events]);
      setNext(page.next);
    } catch (e) {
      setMoreError(errorText(e));
    } finally {
      setLoadingMore(false);
    }
  }

  return (
    <>
      <h1>イベント</h1>
      <p className="sub">終わっていないイベントを、終わりが近い順に 100 件ずつ出します。</p>
      <form
        className="filters"
        onSubmit={(e) => {
          e.preventDefault();
          setSubmitted(query.trim());
        }}
      >
        <label>
          状態
          <select value={status} onChange={(e) => setStatus(e.target.value as Status | '')}>
            <option value="">すべて</option>
            {Object.entries(statuses).map(([v, label]) => <option key={v} value={v}>{label}</option>)}
          </select>
        </label>
        <label>
          タイトルか会場名
          <input type="search" value={query} maxLength={100} onChange={(e) => setQuery(e.target.value)} />
        </label>
        <button type="submit" className="secondary">検索</button>
      </form>
      <Loading loaded={loaded}>
        {(page) => {
          const events = [...page.events, ...more];
          if (events.length === 0 && !next) {
            return <p className="empty">条件に合うイベントはありません。状態や言葉を変えてください。</p>;
          }
          return (
            <>
              <EventList events={events} />
              {moreError && <p role="alert" className="notice error">{moreError}</p>}
              {next && (
                <button type="button" className="secondary" disabled={loadingMore} onClick={loadMore}>
                  {loadingMore ? '読み込んでいます' : '次の 100 件'}
                </button>
              )}
            </>
          );
        }}
      </Loading>
    </>
  );
}
