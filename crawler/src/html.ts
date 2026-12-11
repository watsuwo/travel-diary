import * as cheerio from 'cheerio';
import { isIsoDate, todayInTokyo } from './dates.ts';
import type { CandidateEvent, Genre } from './types.ts';

// 本文のテキスト。ハッシュの比較と AI への入力に使う。
export function extractText(html: string): string {
  const $ = cheerio.load(html);
  $('script, style, noscript, svg, template, iframe').remove();
  // 段落や表の区切りを改行にして、別々の項目がつながらないようにする。
  $('br, p, div, li, dt, dd, tr, h1, h2, h3, h4, h5, h6, section, article, header, footer').after('\n');
  return $('body')
    .text()
    .replace(/[ \t　]+/g, ' ')
    .replace(/\s*\n\s*/g, '\n')
    .trim();
}

// 一覧ページから詳細ページへのリンク。同じホストのものだけ、重複を除いて返す。
export function extractLinks(html: string, pageUrl: string, selector: string): string[] {
  const $ = cheerio.load(html);
  const base = new URL(pageUrl);
  const links = new Set<string>();
  $(selector).each((_, element) => {
    const href = $(element).attr('href');
    if (!href) return;
    try {
      const url = new URL(href, base);
      if (url.host !== base.host) return;
      url.hash = '';
      links.add(url.toString());
    } catch {
      // 壊れた href は無視する。
    }
  });
  return [...links];
}

const EVENT_TYPE_GENRES: Record<string, Genre> = {
  MusicEvent: 'music',
  ExhibitionEvent: 'art',
  VisualArtsEvent: 'art',
  FoodEvent: 'food',
  EducationEvent: 'workshop',
  SaleEvent: 'shopping',
  TheaterEvent: 'stage',
  DanceEvent: 'stage',
  ComedyEvent: 'stage',
  Festival: 'festival',
  SportsEvent: 'sports',
};

const EVENT_TYPES = new Set(['Event', ...Object.keys(EVENT_TYPE_GENRES)]);

function typesOf(node: Record<string, unknown>): string[] {
  const type = node['@type'];
  if (typeof type === 'string') return [type];
  if (Array.isArray(type)) return type.filter((t): t is string => typeof t === 'string');
  return [];
}

function collectNodes(value: unknown, out: Record<string, unknown>[]): void {
  if (Array.isArray(value)) {
    for (const item of value) collectNodes(item, out);
  } else if (value && typeof value === 'object') {
    const node = value as Record<string, unknown>;
    out.push(node);
    if (node['@graph']) collectNodes(node['@graph'], out);
  }
}

function toDate(value: unknown): string | null {
  if (typeof value !== 'string') return null;
  const head = value.slice(0, 10);
  // 時刻とタイムゾーンがあれば日本時間の日付にする。
  if (value.length > 10) {
    const parsed = new Date(value);
    if (!Number.isNaN(parsed.getTime())) return todayInTokyo(parsed);
  }
  return isIsoDate(head) ? head : null;
}

function firstOffer(node: Record<string, unknown>): Record<string, unknown> | null {
  const offers = node['offers'];
  const offer = Array.isArray(offers) ? offers[0] : offers;
  return offer && typeof offer === 'object' ? (offer as Record<string, unknown>) : null;
}

// schema.org の Event（JSON-LD）があれば、AI を使わずに読む。
// ジャンルは型から決め、決まらなければ会場のジャンルにする。
export function extractJsonLdEvents(html: string, fallbackGenre: Genre): CandidateEvent[] {
  const $ = cheerio.load(html);
  const nodes: Record<string, unknown>[] = [];
  $('script[type="application/ld+json"]').each((_, element) => {
    try {
      collectNodes(JSON.parse($(element).text()), nodes);
    } catch {
      // 壊れた JSON-LD は無視する。
    }
  });

  const events: CandidateEvent[] = [];
  for (const node of nodes) {
    const types = typesOf(node);
    if (!types.some((t) => EVENT_TYPES.has(t))) continue;
    const title = typeof node['name'] === 'string' ? node['name'].trim() : '';
    const startsOn = toDate(node['startDate']);
    const endsOn = toDate(node['endDate']) ?? startsOn;
    if (!title || !startsOn || !endsOn) continue;

    const offer = firstOffer(node);
    const price = offer ? Number(offer['price']) : Number.NaN;
    const isYen = !offer || offer['priceCurrency'] === undefined || offer['priceCurrency'] === 'JPY';
    const status = typeof node['eventStatus'] === 'string' ? node['eventStatus'] : '';

    events.push({
      title,
      startsOn,
      endsOn,
      closedDates: [],
      hoursText: null,
      priceText: null,
      priceYen: Number.isInteger(price) && price >= 0 && isYen ? price : null,
      genre: types.map((t) => EVENT_TYPE_GENRES[t]).find((g) => g !== undefined) ?? fallbackGenre,
      requiresReservation: null,
      ticketUrl: offer && typeof offer['url'] === 'string' ? offer['url'] : null,
      cancelled: status.endsWith('EventCancelled'),
      evidence: { title, period: `${String(node['startDate'])} - ${String(node['endDate'] ?? '')}` },
      via: 'json_ld',
    });
  }
  return events;
}
