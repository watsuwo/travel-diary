// 関数 adminConsole が返す形 (firebase/functions/src/consoles/admin.ts と合わせる)。
export type Status = 'pending' | 'published' | 'rejected';

export interface EventRow {
  id: string;
  title: string;
  venueName: string;
  genre: string;
  startsOn: string;
  endsOn: string;
  status: Status;
  cancelledAt: string | null;
  sourceName: string | null;
  sourceUrl: string | null;
}

/** イベントの一覧の 1 回分。続きがあれば next を次の呼び出しの cursor に渡す。 */
export interface EventPage {
  events: EventRow[];
  next: { endsOn: string; id: string } | null;
}

export interface QueueEvent extends EventRow {
  isThisWeekend: boolean;
}

export interface EventDetail extends EventRow {
  closedDates: string[];
  hoursText: string | null;
  priceText: string | null;
  priceYen: number | null;
  requiresReservation: boolean | null;
  ticketUrl: string | null;
  reviewedAt: string | null;
  lastSeenAt: string | null;
  lastVerifiedAt: string | null;
  extracted: unknown;
  source: { id: string; name: string; url: string } | null;
}

export interface Source {
  id: string;
  regionId: string;
  name: string;
  url: string;
  isActive: boolean;
  termsCheckedOn: string | null;
  detailLinkSelector: string | null;
  autoPublish: boolean;
  lastCrawledAt: string | null;
  lastSuccessAt: string | null;
  consecutiveFailures: number;
  lastEventCount: number | null;
  upcomingEvents: number;
  pendingEvents: number;
}

export interface CrawlRun {
  id: string;
  kind: string;
  startedAt: string | null;
  finishedAt: string | null;
  pagesFetched: number;
  pagesChanged: number;
  eventsExtracted: number;
  failures: number;
  errors: { where: string; message: string }[];
}

export interface WeekMetric {
  weekOf: string;
  eventSaves: number;
  pairsSaving: number;
  savesPlanned: number;
  savesVisited: number;
}
