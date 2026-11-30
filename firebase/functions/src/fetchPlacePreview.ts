// 共有された URL のページを取りに行き、行きたい場所の名前の候補を返す (呼び出し可能な関数)。
// 外部サイトへのアクセスはこの関数に閉じ込める (docs/PRODUCT.md「システム構成」)。
// 社内の宛先に向けられないよう (SSRF)、名前を引いた結果の IP も、リダイレクト先も毎回確かめる。読み取りの規則は preview.ts。
import dns from 'node:dns';
import http from 'node:http';
import https from 'node:https';
import { logger } from 'firebase-functions';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { enforceAppCheck } from './appCheck.js';
import { assertNotLimited, byUser, count } from './limits.js';
import { PREVIEWS_PER_USER } from './rateLimit.js';
import {
  PlacePreview,
  PreviewError,
  charsetOf,
  checkUrl,
  extractPreview,
  googleMapsLocation,
  googleMapsPlaceName,
  isPublicAddress,
  parsePreviewRequest,
} from './preview.js';

const MAX_REDIRECTS = 5;
/** 読むのは先頭のこれだけ (題名などは head にある)。 */
const MAX_BODY_BYTES = 512 * 1024;
const TIMEOUT_MS = 8000;
const USER_AGENT = 'Mozilla/5.0 (compatible; OdekakeTechoPreview/1.0)';

/**
 * URL から名前の候補を読む。呼ぶ人はログインしていること。
 * 入力: { url }。返り値: { title, siteName, location: { lat, lng } } (読めなかったものは null)。
 * 費用が膨らまないよう、同時に動く数と、1 人が呼べる回数を絞る (rateLimit.ts)。
 */
export const fetchPlacePreview = onCall(
  { region: 'asia-northeast1', maxInstances: 5, timeoutSeconds: 20, memory: '256MiB', enforceAppCheck },
  async (request): Promise<PlacePreview> => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError('unauthenticated', 'ログインが要る');
    }
    // 外のサイトを読む踏み台にしたり、費用を膨らませたりできないよう、1 人あたりの回数を絞る
    const subjects = [byUser(uid, PREVIEWS_PER_USER)];
    await assertNotLimited('previews', subjects);
    await count('previews', subjects);
    try {
      return await fetchPreview(parsePreviewRequest(request.data));
    } catch (e) {
      if (e instanceof PreviewError) {
        throw new HttpsError(e.code, e.message);
      }
      logger.warn('fetchPlacePreview failed', { error: String(e) });
      throw new HttpsError('unavailable', 'ページを読めなかった');
    }
  },
);

/** リダイレクトをたどってページを読み、名前の候補を返す。 */
export async function fetchPreview(start: URL): Promise<PlacePreview> {
  let url = start;
  const signal = AbortSignal.timeout(TIMEOUT_MS);
  for (let i = 0; i <= MAX_REDIRECTS; i++) {
    checkUrl(url);
    const res = await get(url, signal);
    const location = res.headers.location;
    if (res.status >= 300 && res.status < 400 && location) {
      url = new URL(location, url);
      continue;
    }
    const type = res.headers['content-type'] ?? '';
    if (res.status >= 400 || !/html/i.test(type)) {
      // ページが読めなくても、Google マップの場所の URL なら名前はわかる
      const title = googleMapsPlaceName(url);
      if (title) return { title, siteName: null, location: googleMapsLocation(url) };
      throw new PreviewError('not-found', 'ページに名前がなかった');
    }
    const html = new TextDecoder(charsetOf(type, res.body)).decode(res.body);
    return extractPreview(html, url);
  }
  throw new PreviewError('unavailable', 'リダイレクトが多すぎる');
}

interface Response {
  status: number;
  headers: http.IncomingHttpHeaders;
  body: Uint8Array;
}

/** 1 回だけ GET する (リダイレクトはたどらない)。本文は先頭 MAX_BODY_BYTES まで。 */
function get(url: URL, signal: AbortSignal): Promise<Response> {
  const client = url.protocol === 'https:' ? https : http;
  return new Promise((resolve, reject) => {
    const req = client.get(
      url,
      {
        signal,
        lookup: publicOnlyLookup,
        headers: { 'user-agent': USER_AGENT, accept: 'text/html,application/xhtml+xml', 'accept-language': 'ja,en;q=0.8' },
      },
      (res) => {
        const chunks: Buffer[] = [];
        let size = 0;
        const done = () =>
          resolve({ status: res.statusCode ?? 0, headers: res.headers, body: Buffer.concat(chunks).subarray(0, MAX_BODY_BYTES) });
        res.on('data', (chunk: Buffer) => {
          chunks.push(chunk);
          size += chunk.length;
          if (size >= MAX_BODY_BYTES) {
            res.destroy();
            done();
          }
        });
        res.on('end', done);
        res.on('error', reject);
      },
    );
    req.on('error', reject);
  });
}

/**
 * 名前を引き、公開されていない IP が 1 つでも混じっていたら断る。
 * 接続する IP はこの結果から選ばれるので、確かめたあとで別の IP に変わる (DNS リバインディング) ことはない。
 */
export function publicOnlyLookup(
  hostname: string,
  options: dns.LookupOptions,
  callback: (err: NodeJS.ErrnoException | null, address: string | dns.LookupAddress[], family?: number) => void,
): void {
  dns.lookup(hostname, { ...options, all: true }, (err, addresses) => {
    if (err) return callback(err, []);
    if (addresses.length === 0 || addresses.some((a) => !isPublicAddress(a.address))) {
      return callback(new PreviewError('invalid-argument', '公開されていない宛先は読まない'), []);
    }
    if (options.all) return callback(null, addresses);
    callback(null, addresses[0].address, addresses[0].family);
  });
}
