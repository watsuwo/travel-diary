import type { WeekMetric } from '../types.ts';
import { DateText, Loading, useCall } from '../ui.tsx';

const percent = (n: number, d: number) => (d === 0 ? '—' : `${Math.round((n / d) * 100)}%`);

export function MetricsPage() {
  const loaded = useCall<WeekMetric[]>('weeklyMetrics', { weeks: 8 });
  return (
    <>
      <h1>数字</h1>
      <p className="sub">週ごとに、イベントから行きたいに入れた数です。どのペアかは出しません。「予定にした」「行った」は、いま予定・思い出に入っているものです。</p>
      <Loading loaded={loaded}>
        {(weeks) => (
          <table>
            <thead>
              <tr><th>週(土曜)</th><th>行きたいに入れた</th><th>入れたペア</th><th>予定にした</th><th>行った</th><th>行った / 入れた</th></tr>
            </thead>
            <tbody>
              {weeks.map((w) => (
                <tr key={w.weekOf}>
                  <td><DateText value={w.weekOf} /></td>
                  <td>{w.eventSaves}</td>
                  <td>{w.pairsSaving}</td>
                  <td>{w.savesPlanned}</td>
                  <td>{w.savesVisited}</td>
                  <td>{percent(w.savesVisited, w.eventSaves)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </Loading>
    </>
  );
}
