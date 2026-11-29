import { lookup } from 'node:dns/promises';
import { BlockList, isIP } from 'node:net';
import type { Browser } from 'playwright';
import { isAllowed, parseRobots } from './robots.ts';

// 同じホストへのリクエストの最小間隔。
const MIN_INTERVAL_MS = 1000;
const TIMEOUT_MS = 30_000;
// たどるリダイレクトの上限。
const MAX_REDIRECTS = 5;

// 外 (インターネット) ではないアドレス。巡回先のサイトがここへリダイレクトさせても取りに行かない
// (GitHub Actions の中のサービスや、手元のネットワークを読ませないように)。
const PRIVATE = new BlockList();
for (const [net, prefix] of [
  ['0.0.0.0', 8], ['10.0.0.0', 8], ['100.64.0.0', 10], ['127.0.0.0', 8], ['169.254.0.0', 16],
  ['172.16.0.0', 12], ['192.0.0.0', 24], ['192.168.0.0', 16], ['198.18.0.0', 15], ['224.0.0.0', 3],
] as const) PRIVATE.addSubnet(net, prefix, 'ipv4');
for (const [net, prefix] of [['::', 128], ['::1', 128], ['fc00::', 7], ['fe80::', 10], ['ff00::', 8]] as const) {
  PRIVATE.addSubnet(net, prefix, 'ipv6');
}

/** インターネットのアドレスか。IPv4 を写した IPv6 (::ffff:10.0.0.1) は IPv4 として見る。 */
export function isPublicAddress(address: string): boolean {
  const mapped = /^::ffff:(\d+\.\d+\.\d+\.\d+)$/i.exec(address)?.[1];
  const ip = mapped ?? address;
  const family = isIP(ip);
  if (family === 0) return false;
  return !PRIVATE.check(ip, family === 4 ? 'ipv4' : 'ipv6');
}

export interface FetchedPage {
  url: string;
  status: number;
  html: string;
}

export class RobotsDisallowedError extends Error {}

/** 取りに行かない URL (http・https でない、外でないアドレス、リダイレクトが多すぎる)。 */
export class BlockedUrlError extends Error {}

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

// robots.txt に従い、同じホストへは間隔を空けて取得する。
// JavaScript で描画するサイトだけ Playwright を使う。
export class PoliteFetcher {
  private readonly userAgent: string;
  private readonly lastRequestAt = new Map<string, number>();
  private readonly robots = new Map<string, ReturnType<typeof parseRobots> | 'deny'>();
  private browser: Browser | null = null;

  private readonly allowPrivate: boolean;

  /** [allowPrivate] は、手元のサーバーで確かめるテストのときだけ true にする。 */
  constructor(userAgent: string, options: { allowPrivate?: boolean } = {}) {
    this.userAgent = userAgent;
    this.allowPrivate = options.allowPrivate ?? false;
  }

  async fetch(url: string, options: { browser: boolean }): Promise<FetchedPage> {
    const target = new URL(url);
    await this.check(target);
    await this.waitForTurn(target.host);
    return options.browser ? this.fetchWithBrowser(url) : this.fetchPlain(target);
  }

  /** 取りに行ってよい URL か。リダイレクトの先でも、そのたびに確かめる。 */
  private async check(target: URL): Promise<void> {
    if (target.protocol !== 'http:' && target.protocol !== 'https:') {
      throw new BlockedUrlError(`http・https でない: ${target.href}`);
    }
    if (!this.allowPrivate) {
      const host = target.hostname.replace(/^\[|\]$/g, '');
      const addresses = isIP(host) ? [host] : (await lookup(host, { all: true })).map((a) => a.address);
      if (addresses.length === 0 || !addresses.every(isPublicAddress)) {
        throw new BlockedUrlError(`インターネットのアドレスでない: ${target.host}`);
      }
    }
    if (!(await this.allowedByRobots(target))) {
      throw new RobotsDisallowedError(`robots.txt で禁止されている: ${target.href}`);
    }
  }

  async close(): Promise<void> {
    await this.browser?.close();
    this.browser = null;
  }

  private async waitForTurn(host: string): Promise<void> {
    const last = this.lastRequestAt.get(host);
    if (last !== undefined) {
      const wait = last + MIN_INTERVAL_MS - Date.now();
      if (wait > 0) await sleep(wait);
    }
    this.lastRequestAt.set(host, Date.now());
  }

  private async allowedByRobots(target: URL): Promise<boolean> {
    let rules = this.robots.get(target.origin);
    if (rules === undefined) {
      await this.waitForTurn(target.host);
      try {
        const response = await fetch(new URL('/robots.txt', target.origin), {
          headers: { 'user-agent': this.userAgent },
          signal: AbortSignal.timeout(TIMEOUT_MS),
        });
        if (response.ok) {
          rules = parseRobots(await response.text(), this.userAgent);
        } else if (response.status >= 500) {
          // サーバーの不調で読めないときは、巡回を控える（RFC 9309）。
          rules = 'deny';
        } else {
          rules = [];
        }
      } catch {
        rules = 'deny';
      }
      this.robots.set(target.origin, rules);
    }
    return rules !== 'deny' && isAllowed(rules, target.pathname + target.search);
  }

  // リダイレクトは自分でたどり、先ごとに check で確かめる (自動でたどると、外でないアドレスや robots.txt の禁止に行ける)
  private async fetchPlain(first: URL): Promise<FetchedPage> {
    let url = first;
    for (let hop = 0; ; hop++) {
      const response = await fetch(url, {
        headers: { 'user-agent': this.userAgent, 'accept-language': 'ja' },
        redirect: 'manual',
        signal: AbortSignal.timeout(TIMEOUT_MS),
      });
      const location = response.headers.get('location');
      if (response.status >= 300 && response.status < 400 && location) {
        await response.body?.cancel();
        if (hop >= MAX_REDIRECTS) throw new BlockedUrlError(`リダイレクトが多すぎる: ${first.href}`);
        url = new URL(location, url);
        await this.check(url);
        await this.waitForTurn(url.host);
        continue;
      }
      return { url: url.href, status: response.status, html: response.ok ? await response.text() : '' };
    }
  }

  private async fetchWithBrowser(url: string): Promise<FetchedPage> {
    if (!this.browser) {
      const { chromium } = await import('playwright');
      this.browser = await chromium.launch();
    }
    const context = await this.browser.newContext({ userAgent: this.userAgent, locale: 'ja-JP' });
    try {
      const page = await context.newPage();
      // ページの移動 (リダイレクトを含む) は、先ごとに確かめる。画像などの読み込みは止めない
      await page.route('**/*', async (route) => {
        const request = route.request();
        if (request.isNavigationRequest() && request.frame() === page.mainFrame()) {
          try {
            await this.check(new URL(request.url()));
          } catch {
            return route.abort('blockedbyclient');
          }
        }
        return route.continue();
      });
      const response = await page.goto(url, { waitUntil: 'networkidle', timeout: TIMEOUT_MS });
      const status = response?.status() ?? 0;
      return { url: page.url(), status, html: status >= 200 && status < 300 ? await page.content() : '' };
    } finally {
      await context.close();
    }
  }
}
