// 日付と言葉。言葉はアプリ (app/lib/l10n/app_ja.arb) と docs/glossary.md に合わせる。
import type { Status } from './types.ts';

export const genres: Record<string, string> = {
  cafe: 'カフェ',
  food: 'ご飯',
  art: '展示',
  nature: '自然・公園',
  shopping: '買い物',
  workshop: '体験',
  music: 'ライブ・コンサート',
  stage: '観劇',
  festival: '祭り・マルシェ',
  sports: 'スポーツ観戦',
};

export const statuses: Record<Status, string> = { pending: '確認待ち', published: '公開', rejected: '外した' };

const WEEKDAYS = ['日', '月', '火', '水', '木', '金', '土'];

/** 2026-12-05 → { label: '12月5日', weekday: '土' }。 */
export function dateParts(ymd: string): { label: string; weekday: string } | null {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(ymd);
  if (!m) return null;
  const day = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])));
  return { label: `${Number(m[2])}月${Number(m[3])}日`, weekday: WEEKDAYS[day.getUTCDay()]! };
}

/** 日時 (ISO 8601) を日本時間で「12月3日 18:17」にする。 */
export function dateTime(iso: string | null | undefined): string {
  if (!iso) return 'まだない';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return 'まだない';
  const parts = new Intl.DateTimeFormat('ja-JP', { timeZone: 'Asia/Tokyo', month: 'numeric', day: 'numeric', hour: '2-digit', minute: '2-digit', hour12: false }).formatToParts(d);
  const get = (t: string) => parts.find((p) => p.type === t)?.value ?? '';
  return `${get('month')}月${get('day')}日 ${get('hour')}:${get('minute')}`;
}

/** 休館日の入力 (空白か読点で区切る) を、日付の並びにする。形の違うものは返す。 */
export function parseDates(input: string): { dates: string[]; invalid: string[] } {
  const items = input.split(/[\s,、]+/).filter(Boolean);
  const invalid = items.filter((d) => dateParts(d) === null);
  return { dates: items.filter((d) => dateParts(d) !== null), invalid };
}

/** URL を http・https だけに絞る (イベントの値は巡回先のページから来るので、そのまま href にしない)。 */
export function safeHref(url: string | null | undefined): string | undefined {
  if (!url) return undefined;
  try {
    const u = new URL(url);
    return u.protocol === 'http:' || u.protocol === 'https:' ? u.href : undefined;
  } catch {
    return undefined;
  }
}
