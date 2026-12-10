// イベントの定期収集。docs/event-collection.md を参照。
//
//   node src/main.ts daily            毎日の巡回
//   node src/main.ts verify-thursday  次の週末に開くイベントを、木曜 20 時の知らせ (firebase/functions の sendWeekendEvents) の前に取り直す
//   node src/main.ts verify-weekend   土日の朝に、今日・明日に開くイベントを取り直す
//
// 環境変数: FIREBASE_PROJECT_ID と GOOGLE_APPLICATION_CREDENTIALS (Firestore と Vertex AI。同じサービスアカウント)、
// CRAWLER_CONTACT（User-Agent に入れる連絡先。サポートのページの URL）。
// JSON-LD (schema.org の Event) のないページは、Vertex AI の Gemini で取り出す。GEMINI_MODEL でモデルを変えられる。
// EXTRACT_WITH_AI=false なら AI を使わず、JSON-LD のあるページだけを読む。
import { runDaily, type RunResult } from './daily.ts';
import { todayInTokyo } from './dates.ts';
import { EventStore, type CrawlKind } from './db.ts';
import { firestore } from './firestore.ts';
import { EventExtractor } from './extract.ts';
import { PoliteFetcher } from './fetcher.ts';
import { runVerify } from './verify.ts';

// 安定版 (GA) の Flash。版の一覧は https://docs.cloud.google.com/vertex-ai/generative-ai/docs/learn/model-versions
const DEFAULT_MODEL = 'gemini-3.5-flash';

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
const extractor =
  process.env['EXTRACT_WITH_AI'] === 'false'
    ? null
    : EventExtractor.vertex(process.env['GEMINI_MODEL'] || DEFAULT_MODEL, requireEnv('FIREBASE_PROJECT_ID'));
if (extractor === null) console.log('EXTRACT_WITH_AI=false なので、JSON-LD のあるページだけを読む');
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
