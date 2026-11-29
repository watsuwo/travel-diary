// 週末の案に添える天気。気象庁の天気予報 (JSON) から、地域の土日の天気と降水確率を取り、
// weather/{regionId}_{yyyy-MM-dd} { summary, precipitationProbability, source } に書く (案を作る関数が読む)。
// 気象庁のホームページのコンテンツは、出典を書けば使える (https://www.jma.go.jp/jma/kishou/info/coment.html)。
// 案の画面では「天気: 気象庁」と出す。
import type { Firestore } from 'firebase-admin/firestore';

/** 地域 → 気象庁の府県予報区 (office) と、一次細分区域 (area) のコード。 */
export const JMA_AREAS: Record<string, { office: string; area: string }> = {
  tokyo: { office: '130000', area: '130010' },
};

export interface DayWeather {
  date: string;
  summary: string;
  precipitationProbability: number | null;
}

// 天気のコード (気象庁の天気予報の telop) のうち、よく出るもの。ほかは頭の数字で決める
const TELOPS: Record<string, string> = {
  '100': '晴れ',
  '101': '晴れ時々くもり',
  '102': '晴れ一時雨',
  '103': '晴れ時々雨',
  '104': '晴れ一時雪',
  '110': '晴れのちくもり',
  '111': '晴れのちくもり',
  '112': '晴れのち雨',
  '113': '晴れのち雨',
  '200': 'くもり',
  '201': 'くもり時々晴れ',
  '202': 'くもり一時雨',
  '203': 'くもり時々雨',
  '204': 'くもり一時雪',
  '210': 'くもりのち晴れ',
  '211': 'くもりのち晴れ',
  '212': 'くもりのち雨',
  '213': 'くもりのち雨',
  '300': '雨',
  '301': '雨時々晴れ',
  '302': '雨時々止む',
  '303': '雨時々雪',
  '311': '雨のち晴れ',
  '313': '雨のちくもり',
  '400': '雪',
};

const BY_FIRST_DIGIT: Record<string, string> = { '1': '晴れ', '2': 'くもり', '3': '雨', '4': '雪' };

/** 天気のコードを、短い言葉にする。読めなければ null。 */
export function telop(code: string): string | null {
  return TELOPS[code] ?? BY_FIRST_DIGIT[code[0] ?? ''] ?? null;
}

interface JmaArea {
  area: { code: string };
  weatherCodes?: string[];
  pops?: string[];
}

interface JmaSeries {
  timeDefines: string[];
  areas: JmaArea[];
}

/**
 * 気象庁の予報 (forecast/{office}.json) から、[dates] の天気を取る。
 * 3 日分の予報 (短期) にある日はそちらを、なければ週間予報を使う。予報にない日は返さない。
 */
export function parseForecast(json: unknown, areaCode: string, dates: string[]): DayWeather[] {
  if (!Array.isArray(json)) return [];
  const codes = new Map<string, string>();
  const pops = new Map<string, number>();
  // 週間 (後ろ) から読み、短期 (前) で上書きする
  for (const report of [...json].reverse() as { timeSeries?: JmaSeries[] }[]) {
    for (const series of report.timeSeries ?? []) {
      const area = series.areas.find((a) => a.area.code === areaCode);
      if (!area) continue;
      series.timeDefines.forEach((t, i) => {
        const day = t.slice(0, 10);
        const code = area.weatherCodes?.[i];
        if (code) codes.set(day, code);
        const pop = area.pops?.[i];
        // 降水確率は、天気と同じ並び (1 日に 1 つ) の週間予報のものだけを使う (短期予報は 6 時間ごとで、別の並び)
        if (area.weatherCodes && pop !== undefined && pop !== '') pops.set(day, Number(pop));
      });
    }
  }
  return dates.flatMap((date) => {
    const summary = telop(codes.get(date) ?? '');
    return summary ? [{ date, summary, precipitationProbability: pops.get(date) ?? null }] : [];
  });
}

/** 地域の [dates] の天気を気象庁から取り、Firestore に書く。書いた日の数を返す。 */
export async function saveWeather(
  db: Firestore,
  regionId: string,
  dates: string[],
  fetchJson: (url: string) => Promise<unknown>,
): Promise<number> {
  const jma = JMA_AREAS[regionId];
  if (!jma) return 0;
  const json = await fetchJson(`https://www.jma.go.jp/bosai/forecast/data/forecast/${jma.office}.json`);
  const days = parseForecast(json, jma.area, dates);
  const batch = db.batch();
  for (const d of days) {
    batch.set(db.doc(`weather/${regionId}_${d.date}`), {
      summary: d.summary,
      precipitationProbability: d.precipitationProbability,
      source: '気象庁',
      fetchedAt: new Date().toISOString(),
    });
  }
  await batch.commit();
  return days.length;
}
