import type { WeekMetric } from '../types.ts';
import { DateText, Loading, useCall } from '../ui.tsx';

const percent = (n: number, d: number) => (d === 0 ? '—' : `${Math.round((n / d) * 100)}%`);

export function MetricsPage() {
  const loaded = useCall<WeekMetric[]>('weeklyMetrics', { weeks: 8 });
  return (
    <>
      <h1>数字</h1>
      <p className="sub">週ごとの、ペアの数です。どのペアかは出しません。「行った」は、案から作った予定を思い出にしたペアです。</p>
      <Loading loaded={loaded}>
        {(weeks) => (
          <table>
            <thead>
              <tr><th>週(土曜)</th><th>案を出した</th><th>この案で行く</th><th>行った</th><th>行った / 案を出した</th><th>別の案(回)</th></tr>
            </thead>
            <tbody>
              {weeks.map((w) => (
                <tr key={w.weekOf}>
                  <td><DateText value={w.weekOf} /></td>
                  <td>{w.pairsProposed}</td>
                  <td>{w.pairsAccepted}</td>
                  <td>{w.pairsVisited}</td>
                  <td>{percent(w.pairsVisited, w.pairsProposed)}</td>
                  <td>{w.skips}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </Loading>
    </>
  );
}
