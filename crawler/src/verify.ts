import { cancelledAt, eventFields, NoStructuredDataError, readCandidates } from './candidates.ts';
import { addDays, upcomingSaturday } from './dates.ts';
import { emptyStats, type Deps, type RunResult } from './daily.ts';
import { extractText } from './html.ts';
import { normalizeTitle, sha256 } from './keys.ts';
import type { StoredEvent } from './db.ts';

export type VerifyMode = 'thursday' | 'weekend';

const message = (error: unknown) => (error instanceof Error ? error.message : String(error));

// 木曜（20 時の「今週末のイベント」の知らせの前）と土日の朝に、その週末に開くイベントの詳細ページだけ取り直す。
// 中止、会期の変更、ページが消えたことを、知らせや外出の直前に拾う。
export async function runVerify(deps: Deps, mode: VerifyMode): Promise<RunResult> {
  const { store, today } = deps;
  const stats = emptyStats();
  const alerts: string[] = [];

  // 土曜は土日、日曜はその日だけ (upcomingSaturday は、土曜ならその日)
  const saturday = upcomingSaturday(today);
  const events =
    mode === 'thursday'
      ? await store.publishedEventsBetween(saturday, addDays(saturday, 1))
      : await store.publishedEventsBetween(today, saturday === today ? addDays(today, 1) : today);

  // 同じページは1回だけ取得する。
  const byUrl = new Map<string, StoredEvent[]>();
  for (const event of events) {
    const url = event.page?.url ?? event.source_url;
    byUrl.set(url, [...(byUrl.get(url) ?? []), event]);
  }

  for (const [url, group] of byUrl) {
    try {
      await verifyPage(deps, stats, alerts, { url, group, mode });
    } catch (error) {
      stats.failures++;
      stats.errors.push({ where: url, message: message(error) });
    }
  }
  return { stats, alerts };
}

async function verifyPage(
  deps: Deps,
  stats: RunResult['stats'],
  alerts: string[],
  context: { url: string; group: StoredEvent[]; mode: VerifyMode },
): Promise<void> {
  const { store, fetcher, extractor, today } = deps;
  const { url, group, mode } = context;
  const first = group[0]!;
  const now = new Date().toISOString();

  const fetched = await fetcher.fetch(url);
  stats.pages_fetched++;
  if (fetched.status === 404 || fetched.status === 410) {
    for (const event of group) {
      await store.requireReview(event.id);
      alerts.push(`「${event.title}」の公式ページが消えた（HTTP ${fetched.status}）。確認待ちに戻した`);
    }
    return;
  }
  if (fetched.status < 200 || fetched.status >= 300) {
    throw new Error(`HTTP ${fetched.status}`);
  }

  const page = first.page;
  const venue = first.source?.spot;
  const text = extractText(fetched.html);
  const hash = sha256(text);
  // 運営が直接登録したイベント（ページの記録がない）と、本文が変わっていないページは、取れたことだけ記録する。
  if (!page || !venue || hash === page.content_hash) {
    for (const event of group) await store.updateEvent(event.id, { last_verified_at: now });
    return;
  }

  stats.pages_changed++;
  let candidates;
  try {
    candidates = await readCandidates(extractor, { url, html: fetched.html, text }, venue, today);
  } catch (error) {
    if (!(error instanceof NoStructuredDataError)) throw error;
    // 読めないので確かめられない。ページは開けたので、消えたことにはしない
    stats.errors.push({ where: url, message: error.message });
    return;
  }
  stats.events_extracted += candidates.valid.length;
  for (const event of group) {
    const match = candidates.valid.find((c) =>
      event.page_item_key === 'main' ? candidates.valid.length === 1 : normalizeTitle(c.title) === event.page_item_key,
    );
    if (!match) {
      await store.requireReview(event.id);
      alerts.push(`「${event.title}」が公式ページで見つからなくなった。確認待ちに戻した`);
      continue;
    }
    // 会期や会場が変わっていれば、トリガーで確認待ちに戻る。
    await store.updateEvent(event.id, {
      ...eventFields(match, now),
      last_seen_at: now,
      last_verified_at: now,
      cancelled_at: cancelledAt(match, event.cancelled_at, now),
    });
    if (match.cancelled) {
      const when = mode === 'weekend' ? '今日・明日の' : '今週末の';
      alerts.push(`${when}「${event.title}」に中止の告知が出た`);
    }
  }
  // ハッシュは更新しない。同じページのほかのイベント（今回の対象外）を、次の毎日の巡回で抽出し直すため。
  await store.recordFetch(page.id, { status: fetched.status, hash: null, changed: false, at: now });
}
