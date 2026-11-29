// イベントの定期収集。docs/features/event-collection.md を参照。
//
//   node src/main.ts daily            毎日の巡回
//   node src/main.ts verify-thursday  次の週末のイベントを提案の前に取り直す
//   node src/main.ts verify-weekend   今日の、ペアが決めた週末の案のイベントを取り直す
//
// verify-thursday は、案を作る木曜 20 時 (firebase/functions の sendWeekendSuggestions) の前に、その週末の天気も取る。
// 環境変数: FIREBASE_PROJECT_ID と GOOGLE_APPLICATION_CREDENTIALS (Firestore)、ANTHROPIC_API_KEY、
// CRAWLER_CONTACT（User-Agent に入れる連絡先。サポートのページの URL）。
// CLAUDE_MODEL で抽出のモデルを変えられる。
import { runDaily, type RunResult } from './daily.ts';
import { addDays, todayInTokyo, upcomingSaturday } from './dates.ts';
import { EventStore, type CrawlKind } from './db.ts';
import { firestore } from './firestore.ts';
import { EventExtractor } from './extract.ts';
import { PoliteFetcher } from './fetcher.ts';
import { runVerify } from './verify.ts';
import { JMA_AREAS, saveWeather } from './weather.ts';

const DEFAULT_MODEL = 'claude-opus-5-5';

function requireEnv(name: string): string {
  const value = process.env[name];
  if (!value) throw new Error(`環境変数 ${name} がない`);
  return value;
}

const command = process.argv[2];
const kinds: Record<string, CrawlKind> = { daily: 'daily', 'verify-thursday': 'verify', 'verify-weekend': 'verify' };
const kind = command ? kinds[command] : undefined;
if (!command || !kind) {
  console.error('使い方: node src/main.ts daily | verify-thursday | verify-weekend');
  process.exit(2);
}

requireEnv('FIREBASE_PROJECT_ID');
const db = firestore();
const store = new EventStore(db);
const fetcher = new PoliteFetcher(`odekake-crawler/0.1 (+${requireEnv('CRAWLER_CONTACT')})`);
const extractor = new EventExtractor(process.env['CLAUDE_MODEL'] || DEFAULT_MODEL);
const deps = { store, fetcher, extractor, today: todayInTokyo() };

const runId = await store.startRun(kind);
const startedAt = new Date().toISOString();
let result: RunResult;
try {
  result =
    command === 'daily'
      ? await runDaily(deps, startedAt)
      : await runVerify(deps, command === 'verify-thursday' ? 'thursday' : 'weekend');
} finally {
  await fetcher.close();
}
if (command === 'verify-thursday') {
  // 天気が取れなくても、案は天気なしで作れるので、知らせるだけにする
  const saturday = upcomingSaturday(deps.today);
  for (const region of Object.keys(JMA_AREAS)) {
    try {
      const days = await saveWeather(db, region, [saturday, addDays(saturday, 1)], async (url) => {
        const res = await fetch(url, { headers: { 'User-Agent': `odekake-crawler/0.1 (+${requireEnv('CRAWLER_CONTACT')})` } });
        if (!res.ok) throw new Error(`HTTP ${res.status}`);
        return res.json();
      });
      console.log(`天気 (${region}): ${days} 日分`);
    } catch (error) {
      result.stats.errors.push({ where: `天気 (${region})`, message: error instanceof Error ? error.message : String(error) });
    }
  }
}
await store.finishRun(runId, result.stats);

const { stats, alerts } = result;
console.log(
  `取得 ${stats.pages_fetched} ページ、変化 ${stats.pages_changed} ページ、抽出 ${stats.events_extracted} 件、失敗 ${stats.failures} 件`,
);
for (const error of stats.errors) console.log(`- ${error.where}: ${error.message}`);
if (alerts.length > 0) {
  // GitHub Actions のジョブを失敗にして、通知メールで運営に知らせる。
  for (const alert of alerts) console.error(`::error::${alert}`);
  process.exitCode = 1;
}
