// 週末の案のタイトルと「なぜ今」。AI (Claude API) で書き、使えない・決まりに合わないときは決まった形で書く。
// odekake の supabase/functions/_shared/plan/copy.ts から。AI を呼ぶところ (CopyWriter) は、段階 1 で
// @anthropic-ai/sdk を足してから作る。段階 0 の確認では決まった形の文章だけを使う。
import type { DraftSuggestion, StopGenre } from './compose.js';

export interface SuggestionCopy {
  title: string;
  reasons: string[];
}

export const MAX_TITLE_LENGTH = 24;
export const MAX_REASON_LENGTH = 18;

/** AI に書かせるときの決まり。渡すのは describe() の事実だけ (ふたりのことは渡さない)。 */
export const SYSTEM_PROMPT = `あなたは、ふたりに週末の半日の行き先を毎週1案だけ届けるアプリで、案のタイトルと「なぜ今」を書く担当です。

- タイトルは「清澄白河でアートとコーヒーの午後」のような、行く場所と過ごし方が分かる1行。${MAX_TITLE_LENGTH}文字以内
- 「なぜ今」は、今週末に行く理由を1〜2個。それぞれ${MAX_REASON_LENGTH}文字以内の短い言い切り(例: 企画展が今週末で終わる)
- 書いてよいのは、渡した事実から言えることだけ。混雑、評判、料金など、渡していないことは書かない
- 「あなたにぴったりの」「新しい発見を」「〜を体験しよう」のような宣伝文句、絵文字、記号の飾りを使わない
- 「カップル」「デート」「恋人」は使わない`;

export interface CopyWriter {
  write(draft: DraftSuggestion): Promise<SuggestionCopy>;
}

/** AI に渡す文。場所・時刻・事実だけ。 */
export function describe(draft: DraftSuggestion): string {
  const weekday = weekdayName(draft.date);
  const stops = draft.stops
    .map((s) => `- ${s.startsAt} ${s.name}(${s.isMain ? '主役' : '寄り道'})${s.note ? `: ${s.note}` : ''}`)
    .join('\n');
  const facts = draft.facts.length > 0 ? draft.facts.map((f) => `- ${f}`).join('\n') : '- なし';
  return `場所: ${draft.area}\n日: ${weekday}\n\nタイムライン:\n${stops}\n\n事実:\n${facts}`;
}

export function isValidCopy(copy: SuggestionCopy): boolean {
  return (
    typeof copy.title === 'string' &&
    copy.title.length > 0 &&
    copy.title.length <= MAX_TITLE_LENGTH &&
    Array.isArray(copy.reasons) &&
    copy.reasons.length >= 1 &&
    copy.reasons.length <= 2 &&
    copy.reasons.every((r) => typeof r === 'string' && r.length > 0 && r.length <= MAX_REASON_LENGTH)
  );
}

/** AI で書き、だめなら決まった形にする。[writer] がなければ (鍵のない手元など) はじめから決まった形。 */
export async function writeCopy(draft: DraftSuggestion, writer: CopyWriter | null): Promise<SuggestionCopy> {
  if (writer) {
    try {
      const copy = await writer.write(draft);
      if (isValidCopy(copy)) return withWeatherReason(copy, draft);
      console.warn('文章が決まりに合わない', copy);
    } catch (error) {
      console.warn('文章を書けなかった', error);
    }
  }
  return fallbackCopy(draft);
}

const NOUNS: Record<StopGenre, string> = {
  cafe: 'コーヒー',
  food: 'ご飯',
  art: 'アート',
  nature: '散歩',
  shopping: '買い物',
  workshop: 'ものづくり',
  music: 'ライブ',
  outing: 'おでかけ',
};

/** AI を使えないときの文章。事実から決まった形で作る。 */
export function fallbackCopy(draft: DraftSuggestion): SuggestionCopy {
  const main = draft.stops.find((s) => s.isMain)!;
  const other = draft.stops.find((s) => !s.isMain && s.genre !== main.genre);
  const what = other ? `${NOUNS[main.genre]}と${NOUNS[other.genre]}` : NOUNS[main.genre];
  let title = `${draft.area}で${what}の${weekdayName(draft.date)}`;
  if (title.length > MAX_TITLE_LENGTH) title = `${draft.area}で${NOUNS[main.genre]}の${weekdayName(draft.date)}`;
  if (title.length > MAX_TITLE_LENGTH) title = `${weekdayName(draft.date)}の${main.name}`.slice(0, MAX_TITLE_LENGTH);

  const reasons: string[] = [];
  if (draft.pattern === 'event') {
    reasons.push(draft.facts.some((f) => f.endsWith('今週末で終わる')) ? '会期が今週末まで' : '今週末に開いている');
  } else if (draft.pattern === 'place') {
    reasons.push(main.note === 'ふたりとも行きたい場所' ? 'ふたりとも行きたい場所' : '保存したまま行けていない');
  } else {
    reasons.push('話題の店');
  }
  return withWeatherReason({ title, reasons }, draft);
}

function withWeatherReason(copy: SuggestionCopy, draft: DraftSuggestion): SuggestionCopy {
  const w = draft.weatherSummary;
  if (!w) return { ...copy, reasons: copy.reasons.slice(0, 2) };
  const indoor = draft.stops.every((s) => ['art', 'workshop', 'shopping', 'cafe', 'food'].includes(s.genre));
  const reason = w === '晴れ' ? '晴れて散歩日和' : w === '雨' && indoor ? '雨でも屋内で過ごせる' : `当日は${w}の予報`;
  const others = copy.reasons.filter((r) => !r.includes(w));
  return { ...copy, reasons: [reason, ...others].slice(0, 2) };
}

function weekdayName(date: string): string {
  return new Date(`${date}T00:00:00Z`).getUTCDay() === 0 ? '日曜の午後' : '土曜の午後';
}
