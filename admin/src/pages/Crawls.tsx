import { dateTime } from '../format.ts';
import type { CrawlRun } from '../types.ts';
import { Loading, useCall } from '../ui.tsx';

const KINDS: Record<string, string> = { daily: '毎日の巡回', verify: '取り直し' };

export function CrawlsPage() {
  const loaded = useCall<CrawlRun[]>('crawlRuns');
  return (
    <>
      <h1>巡回の記録</h1>
      <p className="sub">新しいものから 30 回分です。</p>
      <Loading loaded={loaded} empty="巡回の記録はまだありません。">
        {(runs) => (
          <table>
            <thead>
              <tr><th>始めた日時</th><th>種類</th><th>取れたページ</th><th>変わったページ</th><th>取り出したイベント</th><th>失敗</th></tr>
            </thead>
            <tbody>
              {runs.map((r) => (
                <tr key={r.id}>
                  <td>{dateTime(r.startedAt)}{r.finishedAt ? '' : '(終わっていない)'}</td>
                  <td>{KINDS[r.kind] ?? r.kind}</td>
                  <td>{r.pagesFetched}</td>
                  <td>{r.pagesChanged}</td>
                  <td>{r.eventsExtracted}</td>
                  <td>
                    {r.failures}
                    {r.errors.length > 0 && (
                      <details>
                        <summary>失敗の中身</summary>
                        <ul>{r.errors.map((e, i) => <li key={i}><code>{e.where}</code> {e.message}</li>)}</ul>
                      </details>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </Loading>
    </>
  );
}
