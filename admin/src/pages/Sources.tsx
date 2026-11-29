import { dateTime } from '../format.ts';
import type { Source } from '../types.ts';
import { Loading, useCall } from '../ui.tsx';

export function SourcesPage() {
  const loaded = useCall<Source[]>('sources');
  return (
    <>
      <h1>巡回先</h1>
      <p className="sub">巡回先を足すときは、crawler の sources に書いて seed:sources で登録します(docs/event-collection.md の「巡回先」)。</p>
      <Loading loaded={loaded} empty="巡回先はまだありません。">
        {(sources) => (
          <div className="rows">
            {sources.map((s) => (
              <a key={s.id} className="row" href={`#/sources/${encodeURIComponent(s.id)}`}>
                <strong>{s.name}</strong>
                <span>{s.isActive ? '巡回中' : '止めている'}{s.consecutiveFailures > 0 ? `・${s.consecutiveFailures}回続けて失敗` : ''}</span>
                <span>公開 {s.upcomingEvents}件・確認待ち {s.pendingEvents}件</span>
                <span className="sub">最後に取れた日時 {dateTime(s.lastSuccessAt)}</span>
              </a>
            ))}
          </div>
        )}
      </Loading>
    </>
  );
}
