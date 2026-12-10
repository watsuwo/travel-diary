import { dedupeKey, normalizeTitle, pageItemKey } from './keys.ts';
import { extractJsonLdEvents } from './html.ts';
import { validateCandidate } from './validate.ts';
import type { EventExtractor } from './extract.ts';
import type { EventFields, EventStore, Source, SourcePage } from './db.ts';
import type { CandidateEvent } from './types.ts';

export interface PageCandidates {
  valid: CandidateEvent[];
  rejected: { title: string; errors: string[] }[];
}

/** 構造化データ (JSON-LD) がなく、Claude での取り出しも使わない (ANTHROPIC_API_KEY がない) ので読めなかった。 */
export class NoStructuredDataError extends Error {
  constructor() {
    super('構造化データ (JSON-LD) のイベントがない。AI での取り出しは使っていないので読まなかった');
  }
}

// ページのイベントを取り出して確かめる。JSON-LD があればそれを使い、なければ Claude に頼む。
// extractor が null (API キーがない) なら JSON-LD だけを読み、なければ NoStructuredDataError。
export async function readCandidates(
  extractor: EventExtractor | null,
  page: { url: string; html: string; text: string },
  venue: NonNullable<Source['spot']>,
  today: string,
): Promise<PageCandidates> {
  let candidates = extractJsonLdEvents(page.html, venue.genre);
  if (candidates.length === 0) {
    if (extractor === null) throw new NoStructuredDataError();
    candidates = await extractor.extract({ url: page.url, text: page.text, venueName: venue.name ?? '', today });
  }

  const result: PageCandidates = { valid: [], rejected: [] };
  const seenTitles = new Set<string>();
  for (const candidate of candidates) {
    const errors = validateCandidate(candidate, { today, pageText: page.text });
    const title = normalizeTitle(candidate.title);
    if (seenTitles.has(title)) errors.push('同じページに同じタイトルが2つある');
    seenTitles.add(title);
    if (errors.length > 0) {
      result.rejected.push({ title: candidate.title, errors });
    } else {
      result.valid.push(candidate);
    }
  }
  return result;
}

// 巡回のたびに上書きする列。
export function eventFields(candidate: CandidateEvent, at: string): EventFields {
  return {
    title: candidate.title,
    genre: candidate.genre,
    starts_on: candidate.startsOn,
    ends_on: candidate.endsOn,
    closed_dates: candidate.closedDates,
    hours_text: candidate.hoursText,
    price_text: candidate.priceText,
    price_yen: candidate.priceYen,
    requires_reservation: candidate.requiresReservation,
    ticket_url: candidate.ticketUrl,
    extracted: { ...candidate, extracted_at: at },
  };
}

// 中止の告知が出た時刻。前から中止なら、その時刻を保つ。
export function cancelledAt(candidate: CandidateEvent, previous: string | null, at: string): string | null {
  return candidate.cancelled ? (previous ?? at) : null;
}

export type SaveResult = 'inserted' | 'updated' | 'duplicate';

export async function saveCandidate(
  store: EventStore,
  context: { source: Source; venue: NonNullable<Source['spot']>; page: SourcePage; isDetailPage: boolean; eventsOnPage: number; at: string },
  candidate: CandidateEvent,
): Promise<SaveResult> {
  const { source, venue, page, at } = context;
  const key = pageItemKey(candidate.title, context.isDetailPage, context.eventsOnPage);
  const existing = await store.findEvent(page.id, key);
  const fields = {
    ...eventFields(candidate, at),
    last_seen_at: at,
    cancelled_at: cancelledAt(candidate, existing?.cancelled_at ?? null, at),
  };

  if (existing) {
    await store.updateEvent(existing.id, fields);
    return 'updated';
  }

  const inserted = await store.insertEvent({
    ...fields,
    region_id: source.region_id,
    source_id: source.id,
    source_url: page.url,
    page_id: page.id,
    page_item_key: key,
    spot_id: venue.id,
    venue_name: venue.name,
    location: venue.location,
    area: venue.area,
    dedupe_key: dedupeKey(candidate.title, venue.name ?? '', candidate.startsOn, candidate.endsOn),
    review_status: source.auto_publish ? 'published' : 'pending',
    reviewed_at: source.auto_publish ? at : null,
  });
  return inserted ? 'inserted' : 'duplicate';
}
