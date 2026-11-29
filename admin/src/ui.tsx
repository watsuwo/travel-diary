// 画面の部品と、データの読み込み・画面の切り替え。
import { useCallback, useEffect, useState, type ReactNode } from 'react';
import { call, errorText } from './api.ts';
import { dateParts, safeHref, statuses } from './format.ts';
import type { EventRow, QueueEvent } from './types.ts';

/** いまの画面 (#/events/abc → ['events', 'abc'])。 */
export function useRoute(): string[] {
  const read = () => window.location.hash.replace(/^#\/?/, '').split('/').filter(Boolean).map(decodeURIComponent);
  const [route, setRoute] = useState(read);
  useEffect(() => {
    const on = () => setRoute(read());
    window.addEventListener('hashchange', on);
    return () => window.removeEventListener('hashchange', on);
  }, []);
  return route;
}

/** 画面を移るときに、次の画面に出す知らせ (1 回だけ)。 */
let flash: string | null = null;
export const setFlash = (text: string) => {
  flash = text;
};
export function takeFlash(): string | null {
  const text = flash;
  flash = null;
  return text;
}

export const go = (path: string) => {
  window.location.hash = path;
};

type Loaded<T> = { data: T | null; error: string | null; loading: boolean; reload: () => void };

/** 関数を呼んで読み込む。[deps] が変わったら読み直す。 */
export function useCall<T>(action: string, args: Record<string, unknown> = {}, deps: unknown[] = []): Loaded<T> {
  const [state, setState] = useState<{ data: T | null; error: string | null; loading: boolean }>({ data: null, error: null, loading: true });
  const [tick, setTick] = useState(0);
  useEffect(() => {
    let live = true;
    setState((s) => ({ ...s, loading: true, error: null }));
    call<T>(action, args).then(
      (data) => live && setState({ data, error: null, loading: false }),
      (e: unknown) => live && setState({ data: null, error: errorText(e), loading: false }),
    );
    return () => {
      live = false;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [action, tick, ...deps]);
  const reload = useCallback(() => setTick((t) => t + 1), []);
  return { ...state, reload };
}

/** 読み込み中・失敗・空を出し、あれば中身を出す。 */
export function Loading<T>({ loaded, empty, children }: { loaded: Loaded<T>; empty?: ReactNode; children: (data: T) => ReactNode }) {
  if (loaded.error) {
    return (
      <div role="alert" className="notice error">
        <p>{loaded.error}</p>
        <button type="button" className="secondary" onClick={loaded.reload}>再読み込み</button>
      </div>
    );
  }
  if (loaded.data === null) return <p className="sub">読み込んでいます</p>;
  if (empty && Array.isArray(loaded.data) && loaded.data.length === 0) return <p className="empty">{empty}</p>;
  return <>{children(loaded.data)}</>;
}

/** 曜日の文字だけ、土曜は青、日曜は赤にする (アプリの日付と同じ)。 */
export function DateText({ value }: { value: string }) {
  const p = dateParts(value);
  if (!p) return <span>{value || '日付なし'}</span>;
  const cls = p.weekday === '土' ? 'sat' : p.weekday === '日' ? 'sun' : undefined;
  return (
    <span>
      {p.label}(<span className={cls}>{p.weekday}</span>)
    </span>
  );
}

export function Period({ from, to }: { from: string; to: string }) {
  return from === to ? <DateText value={from} /> : <><DateText value={from} />から<DateText value={to} /></>;
}

export function ExternalLink({ href, children }: { href: string | null | undefined; children: ReactNode }) {
  const safe = safeHref(href);
  return safe ? <a href={safe} target="_blank" rel="noopener noreferrer">{children}</a> : <span className="sub">URL なし</span>;
}

export function EventList({ events, fromQueue = false }: { events: (EventRow | QueueEvent)[]; fromQueue?: boolean }) {
  return (
    <div className="rows">
      {events.map((e) => (
        <a key={e.id} className="row" href={`#/events/${encodeURIComponent(e.id)}${fromQueue ? '/queue' : ''}`}>
          <strong>{e.title}</strong>
          <span>{e.venueName}</span>
          <span><Period from={e.startsOn} to={e.endsOn} /></span>
          <span className="sub">{e.cancelledAt ? '中止' : statuses[e.status]}{e.sourceName ? `・巡回先 ${e.sourceName}` : ''}</span>
        </a>
      ))}
    </div>
  );
}
