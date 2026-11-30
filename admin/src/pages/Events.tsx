import { useState } from 'react';
import { statuses } from '../format.ts';
import type { EventRow, Status } from '../types.ts';
import { EventList, Loading, useCall } from '../ui.tsx';

export function EventsPage() {
  const [status, setStatus] = useState<Status | ''>('');
  const [query, setQuery] = useState('');
  const [submitted, setSubmitted] = useState('');
  const loaded = useCall<EventRow[]>('events', { status, query: submitted }, [status, submitted]);
  return (
    <>
      <h1>イベント</h1>
      <p className="sub">終わっていないイベントを、新しい会期の順に 100 件まで出します。</p>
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
      <Loading loaded={loaded} empty="条件に合うイベントはありません。状態や言葉を変えてください。">
        {(events) => <EventList events={events} />}
      </Loading>
    </>
  );
}
