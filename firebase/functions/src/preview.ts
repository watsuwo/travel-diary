// 共有された URL から、行きたい場所の名前などを読み取る (OGP)。ネットワークに出ない部分だけをここに置く。
// 取ってくる処理は fetchPlacePreview.ts。docs/PRODUCT.md「システム構成」。
import { BlockList, isIP } from 'node:net';

export type PreviewErrorCode = 'invalid-argument' | 'not-found' | 'unavailable';

export class PreviewError extends Error {
  constructor(
    readonly code: PreviewErrorCode,
    message: string,
  ) {
    super(message);
  }
}

/** アプリに返すもの。読み取れなかった項目は null。 */
export interface PlacePreview {
  /** 場所の名前の候補 (ページの題名から、サイト名などを除いたもの)。 */
  title: string | null;
  /** サイトの名前 (og:site_name)。 */
  siteName: string | null;
  /** 場所の緯度経度。ページや URL に書かれていれば。 */
  location: GeoLocation | null;
}

export interface GeoLocation {
  lat: number;
  lng: number;
}

export const MAX_URL_LENGTH = 2048;
const MAX_TITLE_LENGTH = 100;

/**
 * 入力 { url } を確かめて URL にする。http・https で、ポートの指定がなく、ID・パスワードを含まないものだけ。
 * (社内の別のポートのサービスなどに向けられないように)
 */
export function parsePreviewRequest(data: unknown): URL {
  const raw = (data as { url?: unknown } | null | undefined)?.url;
  if (typeof raw !== 'string') {
    throw new PreviewError('invalid-argument', 'URL がない');
  }
  const text = raw.trim();
  if (text.length === 0 || text.length > MAX_URL_LENGTH) {
    throw new PreviewError('invalid-argument', 'URL の長さが違う');
  }
  let url: URL;
  try {
    url = new URL(text);
  } catch {
    throw new PreviewError('invalid-argument', 'URL の形が違う');
  }
  checkUrl(url);
  return url;
}

/** 取りに行ってよい URL か (リダイレクト先にも使う)。だめなら PreviewError。 */
export function checkUrl(url: URL): void {
  if (url.protocol !== 'http:' && url.protocol !== 'https:') {
    throw new PreviewError('invalid-argument', 'http か https の URL だけ読める');
  }
  if (url.port !== '' || url.username !== '' || url.password !== '') {
    throw new PreviewError('invalid-argument', 'ポートや ID を含む URL は読まない');
  }
  const host = hostOf(url);
  if (isIP(host) !== 0 && !isPublicAddress(host)) {
    throw new PreviewError('invalid-argument', '公開されていない宛先は読まない');
  }
}

/** URL のホスト名。IPv6 の [ ] は外す。 */
export function hostOf(url: URL): string {
  return url.hostname.replace(/^\[(.*)\]$/, '$1');
}

/**
 * インターネットに公開されていない宛先 (社内・ループバック・メタデータサーバーなど)。
 * BlockList は IPv4 を IPv6 の規則 (::ffff:0:0/96 など) にも当てるので、IPv4 と IPv6 でリストを分ける。
 */
const blockList = (family: 'ipv4' | 'ipv6', ranges: ReadonlyArray<readonly [string, number]>) => {
  const list = new BlockList();
  for (const [net, prefix] of ranges) list.addSubnet(net, prefix, family);
  return list;
};

const privateV4 = blockList('ipv4', [
  ['0.0.0.0', 8],
  ['10.0.0.0', 8],
  ['100.64.0.0', 10],
  ['127.0.0.0', 8],
  ['169.254.0.0', 16], // メタデータサーバー (169.254.169.254) を含む
  ['172.16.0.0', 12],
  ['192.0.0.0', 24],
  ['192.0.2.0', 24],
  ['192.168.0.0', 16],
  ['198.18.0.0', 15],
  ['198.51.100.0', 24],
  ['203.0.113.0', 24],
  ['224.0.0.0', 4],
  ['240.0.0.0', 4],
]);

const privateV6 = blockList('ipv6', [
  ['::', 128],
  ['::1', 128],
  ['::ffff:0:0', 96], // IPv4 を埋め込んだ形。公開サイトでこの形を使うことはないので、まとめて断る
  ['64:ff9b::', 96],
  ['100::', 64],
  ['2001:db8::', 32],
  ['fc00::', 7],
  ['fe80::', 10],
  ['ff00::', 8],
]);

/** IP アドレスが公開されたものか。IP の形でなければ false。 */
export function isPublicAddress(ip: string): boolean {
  switch (isIP(ip)) {
    case 4:
      return !privateV4.check(ip, 'ipv4');
    case 6:
      return !privateV6.check(ip, 'ipv6');
    default:
      return false;
  }
}

/**
 * 文字コードを決める。Content-Type の charset、なければ HTML の先頭の meta、どちらもなければ UTF-8。
 * Node の TextDecoder が知らない名前も UTF-8 にする。
 */
export function charsetOf(contentType: string | undefined, head: Uint8Array): string {
  const fromHeader = /charset\s*=\s*["']?([\w-]+)/i.exec(contentType ?? '')?.[1];
  const ascii = Buffer.from(head.subarray(0, 4096)).toString('latin1');
  const fromMeta = /<meta[^>]+charset\s*=\s*["']?([\w-]+)/i.exec(ascii)?.[1];
  const label = (fromHeader ?? fromMeta ?? 'utf-8').toLowerCase();
  try {
    new TextDecoder(label);
    return label;
  } catch {
    return 'utf-8';
  }
}

/** HTML から名前の候補を読む。Google マップの場所の URL なら、URL の中の名前を先に使う。 */
export function extractPreview(html: string, pageUrl: URL): PlacePreview {
  const meta = readMeta(html);
  const siteName = clean(meta.get('og:site_name'));
  const rawTitle = meta.get('og:title') ?? meta.get('twitter:title') ?? readTitle(html);
  const title = googleMapsPlaceName(pageUrl) ?? stripTabelogArea(stripSiteName(clean(rawTitle), siteName), pageUrl);
  return {
    title: isGenericTitle(title, siteName) ? null : title,
    siteName,
    location: googleMapsLocation(pageUrl) ?? locationFromMeta(meta) ?? locationFromJsonLd(html),
  };
}

/** 緯度経度として正しい値か。0,0 (値がないのと同じことが多い) は外す。 */
export function toLocation(lat: unknown, lng: unknown): GeoLocation | null {
  const la = typeof lat === 'number' ? lat : parseFloat(String(lat ?? ''));
  const ln = typeof lng === 'number' ? lng : parseFloat(String(lng ?? ''));
  if (!Number.isFinite(la) || !Number.isFinite(ln)) return null;
  if (Math.abs(la) > 90 || Math.abs(ln) > 180 || (la === 0 && ln === 0)) return null;
  return { lat: la, lng: ln };
}

/**
 * Google マップの URL の緯度経度。場所そのものの座標 (!3d…!4d…) を、地図の中心 (@…,…) より先に使う。
 */
export function googleMapsLocation(url: URL): GeoLocation | null {
  if (!isGoogleHost(url.hostname) || !url.pathname.startsWith('/maps')) return null;
  const href = decodeURIComponent(url.href);
  const pin = /!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)/.exec(href);
  if (pin) return toLocation(pin[1], pin[2]);
  const center = /@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)/.exec(href);
  if (center) return toLocation(center[1], center[2]);
  const q = url.searchParams.get('q') ?? url.searchParams.get('ll') ?? '';
  const m = /^\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*$/.exec(q);
  return m ? toLocation(m[1], m[2]) : null;
}

/** meta タグの緯度経度 (place:location・og:latitude・geo.position・ICBM)。 */
function locationFromMeta(meta: Map<string, string>): GeoLocation | null {
  for (const [lat, lng] of [
    ['place:location:latitude', 'place:location:longitude'],
    ['og:latitude', 'og:longitude'],
  ]) {
    const loc = toLocation(meta.get(lat), meta.get(lng));
    if (loc) return loc;
  }
  for (const key of ['geo.position', 'icbm']) {
    const parts = meta.get(key)?.split(/[;,]/);
    if (parts?.length === 2) {
      const loc = toLocation(parts[0], parts[1]);
      if (loc) return loc;
    }
  }
  return null;
}

/** schema.org の JSON-LD などに書かれた "latitude": …, "longitude": … (食べログなど)。 */
function locationFromJsonLd(html: string): GeoLocation | null {
  const m = /"latitude"\s*:\s*"?(-?\d+(?:\.\d+)?)"?\s*,\s*"longitude"\s*:\s*"?(-?\d+(?:\.\d+)?)/.exec(html);
  return m ? toLocation(m[1], m[2]) : null;
}

/** ログインしていないと中身を見せないサイトが返す、サイト名だけの題名。名前としては使わない。 */
const GENERIC_TITLES = new Set(['instagram', 'tiktok', 'x', 'twitter', 'facebook', 'youtube', 'google maps', 'google マップ']);

function isGenericTitle(title: string | null, siteName: string | null): boolean {
  if (!title) return false;
  const t = title.toLowerCase();
  return GENERIC_TITLES.has(t) || t === siteName?.toLowerCase();
}

/** Google マップの場所の URL (…/maps/place/<名前>/…) から名前を読む。違う URL なら null。 */
export function googleMapsPlaceName(url: URL): string | null {
  if (!isGoogleHost(url.hostname)) return null;
  const m = /^\/maps\/place\/([^/]+)/.exec(url.pathname);
  if (!m) return null;
  try {
    return clean(decodeURIComponent(m[1].replace(/\+/g, ' ')));
  } catch {
    return null;
  }
}

/** www.google.com・google.co.jp など。google.com.evil.example のような名前は外す。 */
function isGoogleHost(hostname: string): boolean {
  return /^(www\.|maps\.)?google\.(com|[a-z]{2}|com?\.[a-z]{2})$/.test(hostname);
}

/**
 * 1 つのタグとして読む長さの上限。ページは相手 (保存元のサイト) が自由に書けるので、
 * 長い 1 つのタグや閉じないタグで、正規表現の後戻りが長引かないようにする (ReDoS。docs/security.md)。
 */
export const MAX_TAG_LENGTH = 2048;

/** A〜Z だけを小文字にする。toLowerCase() と違い長さが変わらないので、位置をもとの文字列にそのまま使える。 */
function asciiLower(text: string): string {
  return text.replace(/[A-Z]/g, (c) => c.toLowerCase());
}

/** <title> の中身。閉じていない・長すぎるものは読まない。indexOf で探すので、ページの長さに比例する時間で終わる。 */
export function readTitle(html: string): string | undefined {
  const lower = asciiLower(html);
  const open = lower.indexOf('<title');
  if (open === -1) return undefined;
  const start = lower.indexOf('>', open);
  if (start === -1 || start - open > MAX_TAG_LENGTH) return undefined;
  const end = lower.indexOf('</title>', start);
  if (end === -1 || end - start > MAX_TAG_LENGTH) return undefined;
  return html.slice(start + 1, end);
}

/** <meta …> のタグを順に返す。長すぎるタグは飛ばす。indexOf で探すので、ページの長さに比例する時間で終わる。 */
export function* metaTags(html: string): Generator<string> {
  const lower = asciiLower(html);
  let i = 0;
  while ((i = lower.indexOf('<meta', i)) !== -1) {
    const next = lower.charAt(i + 5);
    // <metadata> などは別のタグ (もとの正規表現の \b と同じ)
    if (/[a-z0-9_]/.test(next)) {
      i += 5;
      continue;
    }
    const end = lower.indexOf('>', i);
    if (end === -1) return;
    if (end - i <= MAX_TAG_LENGTH) yield html.slice(i, end + 1);
    i = end + 1;
  }
}

/** meta タグの property / name と content の組。最初に出たものを使う。 */
function readMeta(html: string): Map<string, string> {
  const out = new Map<string, string>();
  for (const tag of metaTags(html)) {
    const attrs = new Map<string, string>();
    for (const m of tag.matchAll(/([\w:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+))/g)) {
      attrs.set(m[1].toLowerCase(), m[2] ?? m[3] ?? m[4] ?? '');
    }
    const key = (attrs.get('property') ?? attrs.get('name'))?.toLowerCase();
    const content = attrs.get('content');
    if (key && content !== undefined && !out.has(key)) out.set(key, decodeEntities(content));
  }
  return out;
}

/** 題名の後ろに付いたサイト名 (「店名 - 食べログ」の「 - 食べログ」) を除く。除くと空になるならそのまま。 */
/**
 * 食べログの題名の後ろの「(エリア/ジャンル)」を除く (「喫茶 ふたり (渋谷/喫茶店)」→「喫茶 ふたり」)。
 * 店の名前に括弧が入ることもあるので、食べログのページで、括弧の中に「/」があるときだけ。
 */
export function stripTabelogArea(title: string | null, pageUrl: URL): string | null {
  if (!title || !/(^|\.)tabelog\.com$/.test(pageUrl.hostname)) return title;
  const stripped = title.replace(/\s*[(（][^()（）]*\/[^()（）]*[)）]$/, '').trim();
  return stripped.length > 0 ? stripped : title;
}

function stripSiteName(title: string | null, siteName: string | null): string | null {
  if (!title || !siteName) return title;
  for (const sep of [' - ', ' | ', ' – ', ' — ', '｜']) {
    const suffix = `${sep}${siteName}`;
    if (title.endsWith(suffix) && title.length > suffix.length) {
      return title.slice(0, -suffix.length).trim();
    }
  }
  return title;
}

/** 空白をつめ、長すぎるものは切る。空なら null。 */
function clean(text: string | undefined | null): string | null {
  if (text == null) return null;
  const t = decodeEntities(text).replace(/\s+/g, ' ').trim();
  if (t.length === 0) return null;
  return [...t].slice(0, MAX_TITLE_LENGTH).join('');
}

const named: Record<string, string> = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ' };

export function decodeEntities(text: string): string {
  return text.replace(/&(#x[0-9a-f]+|#\d+|[a-z]+);/gi, (all, body: string) => {
    if (body[0] === '#') {
      const code = body[1] === 'x' || body[1] === 'X' ? parseInt(body.slice(2), 16) : parseInt(body.slice(1), 10);
      return Number.isFinite(code) && code > 0 && code <= 0x10ffff ? String.fromCodePoint(code) : all;
    }
    return named[body.toLowerCase()] ?? all;
  });
}
