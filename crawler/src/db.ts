import { createHash } from 'node:crypto';
import { FieldValue, type DocumentData, type Firestore, type QueryDocumentSnapshot } from 'firebase-admin/firestore';
import type { Genre } from './types.ts';

// 収集の置き場所 (Firestore)。サーバー用の認証情報 (サービスアカウント) で読み書きする。
// アプリからはどれも読めない・書けない (firebase/firestore.rules)。案を作る関数 (firebase/functions/src/suggestion/generate.ts) が読む。
//
//   eventSources/{id}   巡回先 { regionId, name, url, spotId, needsBrowser, detailLinkSelector, autoPublish, isActive,
//                                termsCheckedOn, consecutiveFailures, lastEventCount, lastCrawledAt, lastSuccessAt }
//   sourcePages/{id}    巡回したページ { sourceId, url, contentHash, httpStatus, lastListedAt, lastFetchedAt, lastChangedAt }
//   events/{id}         イベント { regionId, status (pending | published | rejected), title, genre, spotId, venueName,
//                                startsOn, endsOn, closedDates, priceYen, requiresReservation, lat, lng, area,
//                                sourceId, sourceUrl, pageId, pageItemKey, dedupeKey, cancelledAt, lastSeenAt, ... }
//   spots/{id}          施設・店 { regionId, source, name, genre, lat, lng, area, isTrending }
//   crawlRuns/{id}      巡回の記録
//
// odekake (Supabase) の表の列名 (snake_case) を、ここで Firestore の項目名 (camelCase) にする。
// daily.ts・verify.ts・candidates.ts は列名のまま書く。

export interface LatLng {
  lat: number;
  lng: number;
}

export interface Source {
  id: string;
  region_id: string;
  name: string;
  url: string;
  needs_browser: boolean;
  detail_link_selector: string | null;
  auto_publish: boolean;
  consecutive_failures: number;
  last_event_count: number | null;
  // 会場の施設。施設の公式サイトだけを巡回するので、これがない巡回先は扱わない。
  spot: { id: string; name: string | null; genre: Genre; location: LatLng | null; area: string | null } | null;
}

export interface SourcePage {
  id: string;
  url: string;
  content_hash: string | null;
}

export interface StoredEvent {
  id: string;
  title: string;
  source_url: string;
  page_item_key: string | null;
  cancelled_at: string | null;
  page: SourcePage | null;
  source: Pick<Source, 'id' | 'needs_browser' | 'spot'> | null;
}

export type EventFields = Record<string, unknown>;

export type CrawlKind = 'daily' | 'verify';

export interface RunStats {
  pages_fetched: number;
  pages_changed: number;
  events_extracted: number;
  failures: number;
  errors: { where: string; message: string }[];
}

const camel = (key: string) => key.replace(/_([a-z])/g, (_, c: string) => c.toUpperCase());

/** 列名 (snake_case) の値を、Firestore の項目にする。会場の位置は lat・lng に、確認の状態は status にする。 */
export function toDoc(fields: EventFields): DocumentData {
  const doc: DocumentData = {};
  for (const [key, value] of Object.entries(fields)) {
    if (value === undefined) continue;
    if (key === 'location') {
      const at = value as LatLng | null;
      doc['lat'] = at?.lat ?? null;
      doc['lng'] = at?.lng ?? null;
    } else if (key === 'review_status') {
      doc['status'] = value;
    } else {
      doc[camel(key)] = value;
    }
  }
  return doc;
}

/** ページの文書の ID。巡回先と URL で決まる (同じページを 2 つ作らない)。 */
export function pageId(sourceId: string, url: string): string {
  return createHash('sha256').update(`${sourceId}|${url}`).digest('hex').slice(0, 20);
}

const sameDates = (a: unknown, b: unknown) => JSON.stringify(a ?? []) === JSON.stringify(b ?? []);

/**
 * 公開済みのイベントの会期・休みの日・タイトル・料金などが巡回で変わったら、確認待ちに戻す (運営が公式サイトを見て判断する)。
 * 運営が確認した上で直すとき (reviewedAt も変えるとき) は戻さない。odekake の events_require_review_on_change に、タイトル・料金などを足したもの。
 */
export function requiresReview(before: DocumentData, update: DocumentData): boolean {
  if (before['status'] !== 'published' || ('status' in update && update['status'] !== 'published')) return false;
  if ('reviewedAt' in update && update['reviewedAt'] !== before['reviewedAt']) return false;
  const changed = (k: string) => k in update && (k === 'closedDates' ? !sameDates(update[k], before[k]) : update[k] !== before[k]);
  // タイトル・料金・チケットの URL が変わったときも戻す (公開したあとにサイトが書き換えられても、確かめずに出さない)
  return ['title', 'genre', 'startsOn', 'endsOn', 'closedDates', 'priceYen', 'requiresReservation', 'ticketUrl', 'venueName', 'lat', 'lng'].some(changed);
}

function sourceFrom(id: string, s: DocumentData, spot: DocumentData | undefined, spotId: string | null): Source {
  const at = typeof spot?.['lat'] === 'number' && typeof spot?.['lng'] === 'number' ? { lat: spot['lat'], lng: spot['lng'] } : null;
  return {
    id,
    region_id: String(s['regionId']),
    name: String(s['name']),
    url: String(s['url']),
    needs_browser: s['needsBrowser'] === true,
    detail_link_selector: typeof s['detailLinkSelector'] === 'string' ? s['detailLinkSelector'] : null,
    auto_publish: s['autoPublish'] === true,
    consecutive_failures: typeof s['consecutiveFailures'] === 'number' ? s['consecutiveFailures'] : 0,
    last_event_count: typeof s['lastEventCount'] === 'number' ? s['lastEventCount'] : null,
    spot: spot && spotId
      ? { id: spotId, name: spot['name'] ?? null, genre: spot['genre'], location: at, area: spot['area'] ?? null }
      : null,
  };
}

export class EventStore {
  private readonly db: Firestore;

  constructor(db: Firestore) {
    this.db = db;
  }

  private async sourceById(id: string): Promise<Source | null> {
    const s = (await this.db.doc(`eventSources/${id}`).get()).data();
    if (!s) return null;
    const spotId = typeof s['spotId'] === 'string' ? s['spotId'] : null;
    const spot = spotId ? (await this.db.doc(`spots/${spotId}`).get()).data() : undefined;
    return sourceFrom(id, s, spot, spotId);
  }

  async activeSources(): Promise<Source[]> {
    const snap = await this.db.collection('eventSources').where('isActive', '==', true).get();
    const sources = await Promise.all(snap.docs.map((d) => this.sourceById(d.id)));
    return sources.filter((s): s is Source => s !== null).sort((a, b) => a.id.localeCompare(b.id));
  }

  async listPage(sourceId: string, url: string, listedAt: string): Promise<SourcePage> {
    const ref = this.db.doc(`sourcePages/${pageId(sourceId, url)}`);
    await ref.set({ sourceId, url, lastListedAt: listedAt }, { merge: true });
    const data = (await ref.get()).data()!;
    return { id: ref.id, url, content_hash: typeof data['contentHash'] === 'string' ? data['contentHash'] : null };
  }

  async recordFetch(pageId: string, fields: { status: number; hash: string | null; changed: boolean; at: string }) {
    const update: DocumentData = { httpStatus: fields.status, lastFetchedAt: fields.at };
    if (fields.hash !== null) update['contentHash'] = fields.hash;
    if (fields.changed) update['lastChangedAt'] = fields.at;
    await this.db.doc(`sourcePages/${pageId}`).update(update);
  }

  async findEvent(pageId: string, pageItemKey: string): Promise<{ id: string; cancelled_at: string | null } | null> {
    const snap = await this.db
      .collection('events')
      .where('pageId', '==', pageId)
      .where('pageItemKey', '==', pageItemKey)
      .limit(1)
      .get();
    const d = snap.docs[0];
    return d ? { id: d.id, cancelled_at: d.get('cancelledAt') ?? null } : null;
  }

  // 足せたら true。タイトル・会場・会期が完全に同じイベントがすでにあれば false (別の収集元で登録済み)。
  // 巡回は 1 つずつ動かす (GitHub Actions の concurrency) ので、確かめてから足せば重ならない。
  async insertEvent(fields: EventFields): Promise<boolean> {
    const doc = toDoc(fields);
    return this.db.runTransaction(async (tx) => {
      const same = await tx.get(this.db.collection('events').where('dedupeKey', '==', doc['dedupeKey']).limit(1));
      if (!same.empty) return false;
      tx.create(this.db.collection('events').doc(), { ...doc, createdAt: FieldValue.serverTimestamp() });
      return true;
    });
  }

  async updateEvent(id: string, fields: EventFields): Promise<void> {
    const ref = this.db.doc(`events/${id}`);
    const update = toDoc(fields);
    await this.db.runTransaction(async (tx) => {
      const before = (await tx.get(ref)).data() ?? {};
      const extra = requiresReview(before, update) ? { status: 'pending', reviewedAt: null } : {};
      tx.update(ref, { ...update, ...extra, updatedAt: FieldValue.serverTimestamp() });
    });
  }

  // 本文が変わっていないページのイベントを「見つかった」ことにする。件数を返す。
  async markPageEventsSeen(pageId: string, at: string): Promise<number> {
    const snap = await this.db.collection('events').where('pageId', '==', pageId).get();
    const seen = snap.docs.filter((d) => d.get('status') !== 'rejected');
    const writer = this.db.bulkWriter();
    for (const d of seen) void writer.update(d.ref, { lastSeenAt: at });
    await writer.close();
    return seen.length;
  }

  // 確認待ちに戻す。運営が公式サイトを見て判断する。
  async requireReview(id: string): Promise<void> {
    await this.db.doc(`events/${id}`).update({ status: 'pending', reviewedAt: null });
  }

  async sourceSucceeded(id: string, at: string, eventCount: number): Promise<void> {
    await this.db
      .doc(`eventSources/${id}`)
      .update({ lastCrawledAt: at, lastSuccessAt: at, consecutiveFailures: 0, lastEventCount: eventCount });
  }

  async sourceFailed(source: Source, at: string): Promise<number> {
    const failures = source.consecutive_failures + 1;
    await this.db.doc(`eventSources/${source.id}`).update({ lastCrawledAt: at, consecutiveFailures: failures });
    return failures;
  }

  private async storedEvents(docs: QueryDocumentSnapshot[]): Promise<StoredEvent[]> {
    const sources = new Map<string, Promise<Source | null>>();
    const pages = new Map<string, Promise<DocumentData | undefined>>();
    return Promise.all(
      docs.map(async (d) => {
        const sourceId = d.get('sourceId') as string | undefined;
        const pid = d.get('pageId') as string | undefined;
        if (sourceId && !sources.has(sourceId)) sources.set(sourceId, this.sourceById(sourceId));
        if (pid && !pages.has(pid)) pages.set(pid, this.db.doc(`sourcePages/${pid}`).get().then((s) => s.data()));
        const source = sourceId ? await sources.get(sourceId)! : null;
        const page = pid ? await pages.get(pid)! : undefined;
        return {
          id: d.id,
          title: String(d.get('title')),
          source_url: String(d.get('sourceUrl') ?? ''),
          page_item_key: d.get('pageItemKey') ?? null,
          cancelled_at: d.get('cancelledAt') ?? null,
          page: page && pid ? { id: pid, url: String(page['url']), content_hash: page['contentHash'] ?? null } : null,
          source: source ? { id: source.id, needs_browser: source.needs_browser, spot: source.spot } : null,
        };
      }),
    );
  }

  // 会期が [from, to] と重なる、公開済みで中止になっていないイベント。
  async publishedEventsBetween(from: string, to: string): Promise<StoredEvent[]> {
    const snap = await this.db.collection('events').where('status', '==', 'published').where('startsOn', '<=', to).get();
    return this.storedEvents(snap.docs.filter((d) => d.get('endsOn') >= from && d.get('cancelledAt') == null));
  }

  // その日に出かける、ペアが決めた週末の案に入っているイベント。
  async eventsInConfirmedPlans(date: string): Promise<StoredEvent[]> {
    const accepted = await this.db
      .collectionGroup('suggestions')
      .where('status', '==', 'accepted')
      .where('date', '==', date)
      .get();
    const ids = new Set<string>();
    for (const s of accepted.docs) {
      for (const stop of (s.get('stops') as { eventId?: unknown }[] | undefined) ?? []) {
        if (typeof stop.eventId === 'string') ids.add(stop.eventId);
      }
    }
    if (ids.size === 0) return [];
    const docs = await this.db.getAll(...[...ids].map((id) => this.db.doc(`events/${id}`)));
    return this.storedEvents(docs.filter((d): d is QueryDocumentSnapshot => d.exists));
  }

  async startRun(kind: CrawlKind): Promise<string> {
    const ref = await this.db.collection('crawlRuns').add({ kind, startedAt: new Date().toISOString() });
    return ref.id;
  }

  async finishRun(id: string, stats: RunStats): Promise<void> {
    await this.db.doc(`crawlRuns/${id}`).update({ ...toDoc(stats as unknown as EventFields), finishedAt: new Date().toISOString() });
  }
}
