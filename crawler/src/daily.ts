import { NoStructuredDataError, readCandidates, saveCandidate } from './candidates.ts';
import { extractLinks, extractText } from './html.ts';
import { sha256 } from './keys.ts';
import type { EventStore, RunStats, Source } from './db.ts';
import type { EventExtractor } from './extract.ts';
import type { FetchedPage, PoliteFetcher } from './fetcher.ts';

// 3回続けて失敗した巡回先は知らせる。
const FAILURE_ALERT_THRESHOLD = 3;

export interface Deps {
  store: EventStore;
  fetcher: PoliteFetcher;
  /** Claude での取り出し。API キーがなければ null (JSON-LD のあるページだけを読む)。 */
  extractor: EventExtractor | null;
  today: string;
}

export interface RunResult {
  stats: RunStats;
  // ジョブを失敗にして運営に知らせること。
  alerts: string[];
}

const isOk = (page: FetchedPage) => page.status >= 200 && page.status < 300;
const message = (error: unknown) => (error instanceof Error ? error.message : String(error));

export function emptyStats(): RunStats {
  return { pages_fetched: 0, pages_changed: 0, events_extracted: 0, failures: 0, errors: [] };
}

// 毎日の巡回。docs/event-collection.md の「1 回の巡回でやること」。
export async function runDaily(deps: Deps, runStartedAt: string): Promise<RunResult> {
  const { store, fetcher } = deps;
  const stats = emptyStats();
  const alerts: string[] = [];

  for (const source of await store.activeSources()) {
    const venue = source.spot;
    if (!venue?.name || !venue.location) {
      stats.errors.push({ where: source.url, message: '会場の施設（運営が登録したスポット）が紐づいていない' });
      continue;
    }

    let list: FetchedPage;
    try {
      list = await fetcher.fetch(source.url);
      stats.pages_fetched++;
      if (!isOk(list)) throw new Error(`一覧ページが HTTP ${list.status}`);
    } catch (error) {
      const failures = await store.sourceFailed(source, runStartedAt);
      stats.failures++;
      stats.errors.push({ where: source.url, message: message(error) });
      if (failures >= FAILURE_ALERT_THRESHOLD) {
        alerts.push(`${source.name}: ${failures}回続けて取得に失敗（${message(error)}）`);
      }
      continue;
    }

    const isDetailPage = source.detail_link_selector !== null;
    // 詳細ページは、登録した巡回先と同じホストのものだけ (一覧がリダイレクトした先のホストは基準にしない)
    const urls = isDetailPage ? extractLinks(list.html, source.url, source.detail_link_selector!) : [source.url];
    let eventCount = 0;
    for (const url of urls) {
      try {
        eventCount += await crawlPage(deps, stats, { source, venue, url, list, isDetailPage, at: runStartedAt });
      } catch (error) {
        stats.failures++;
        stats.errors.push({ where: url, message: message(error) });
      }
    }

    await store.sourceSucceeded(source.id, runStartedAt, eventCount);
    if ((source.last_event_count ?? 0) > 0 && eventCount === 0) {
      alerts.push(`${source.name}: 前回は ${source.last_event_count} 件取れていたが 0 件になった（サイトの構造の変化を疑う）`);
    }
  }
  return { stats, alerts };
}

// 1ページを取得し、本文が変わっていればイベントを取り出して保存する。見つかったイベントの数を返す。
async function crawlPage(
  deps: Deps,
  stats: RunStats,
  context: {
    source: Source;
    venue: NonNullable<Source['spot']>;
    url: string;
    list: FetchedPage;
    isDetailPage: boolean;
    at: string;
  },
): Promise<number> {
  const { store, fetcher, extractor, today } = deps;
  const { source, venue, url, at } = context;
  const page = await store.listPage(source.id, url, at);

  let fetched = context.list;
  if (url !== source.url) {
    fetched = await fetcher.fetch(url);
    stats.pages_fetched++;
  }
  if (!isOk(fetched)) {
    // 取れなかったページのイベントは「見つからなかった」扱いになり、提案に使われなくなる。
    await store.recordFetch(page.id, { status: fetched.status, hash: null, changed: false, at });
    throw new Error(`HTTP ${fetched.status}`);
  }

  const text = extractText(fetched.html);
  const hash = sha256(text);
  if (hash === page.content_hash) {
    await store.recordFetch(page.id, { status: fetched.status, hash: null, changed: false, at });
    return store.markPageEventsSeen(page.id, at);
  }

  stats.pages_changed++;
  let candidates;
  try {
    candidates = await readCandidates(extractor, { url: page.url, html: fetched.html, text }, venue, today);
  } catch (error) {
    // 抽出の失敗はページが消えたわけではないので、前回までのイベントは残す。
    // ハッシュは更新せず、次の巡回でもう一度抽出する。
    await store.recordFetch(page.id, { status: fetched.status, hash: null, changed: false, at });
    const seen = await store.markPageEventsSeen(page.id, at);
    if (error instanceof NoStructuredDataError) {
      // 失敗ではない (巡回先の形の問題)。運営が手で足すか、JSON-LD のある詳細ページを巡回先にする
      stats.errors.push({ where: url, message: error.message });
      return seen;
    }
    stats.failures++;
    stats.errors.push({ where: url, message: `抽出に失敗: ${message(error)}` });
    return seen;
  }

  for (const rejected of candidates.rejected) {
    stats.errors.push({ where: url, message: `「${rejected.title}」を保存しなかった: ${rejected.errors.join('、')}` });
  }
  for (const candidate of candidates.valid) {
    const result = await saveCandidate(
      store,
      { source, venue, page, isDetailPage: context.isDetailPage, eventsOnPage: candidates.valid.length, at },
      candidate,
    );
    if (result === 'duplicate') {
      stats.errors.push({ where: url, message: `「${candidate.title}」は別の収集元で登録済み` });
    }
  }
  stats.events_extracted += candidates.valid.length;
  await store.recordFetch(page.id, { status: fetched.status, hash, changed: true, at });
  return candidates.valid.length;
}
