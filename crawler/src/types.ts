// イベントのジャンル (firebase/functions/src/events/feed.ts の GENRES) と同じ並び。
export const GENRES = [
  'cafe',
  'food',
  'art',
  'nature',
  'shopping',
  'workshop',
  'music',
  'stage',
  'festival',
  'sports',
] as const;

export type Genre = (typeof GENRES)[number];

// ページから取り出したイベント1件。保存する前に validate.ts で確かめる。
export interface CandidateEvent {
  title: string;
  startsOn: string;
  endsOn: string;
  closedDates: string[];
  hoursText: string | null;
  priceText: string | null;
  priceYen: number | null;
  genre: Genre;
  requiresReservation: boolean | null;
  ticketUrl: string | null;
  cancelled: boolean;
  // 根拠にした原文。本文の中に見つからなければ保存しない。
  evidence: { title: string; period: string };
  // どこから取ったか。events.extracted に残す。
  via: 'json_ld' | 'ai';
}
