import type { Browser } from 'playwright';
import { isAllowed, parseRobots } from './robots.ts';

// 同じホストへのリクエストの最小間隔。
const MIN_INTERVAL_MS = 1000;
const TIMEOUT_MS = 30_000;

export interface FetchedPage {
  url: string;
  status: number;
  html: string;
}

export class RobotsDisallowedError extends Error {}

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

// robots.txt に従い、同じホストへは間隔を空けて取得する。
// JavaScript で描画するサイトだけ Playwright を使う。
export class PoliteFetcher {
  private readonly userAgent: string;
  private readonly lastRequestAt = new Map<string, number>();
  private readonly robots = new Map<string, ReturnType<typeof parseRobots> | 'deny'>();
  private browser: Browser | null = null;

  constructor(userAgent: string) {
    this.userAgent = userAgent;
  }

  async fetch(url: string, options: { browser: boolean }): Promise<FetchedPage> {
    const target = new URL(url);
    if (!(await this.allowedByRobots(target))) {
      throw new RobotsDisallowedError(`robots.txt で禁止されている: ${url}`);
    }
    await this.waitForTurn(target.host);
    return options.browser ? this.fetchWithBrowser(url) : this.fetchPlain(url);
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

  private async fetchPlain(url: string): Promise<FetchedPage> {
    const response = await fetch(url, {
      headers: { 'user-agent': this.userAgent, 'accept-language': 'ja' },
      redirect: 'follow',
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    return { url: response.url || url, status: response.status, html: response.ok ? await response.text() : '' };
  }

  private async fetchWithBrowser(url: string): Promise<FetchedPage> {
    if (!this.browser) {
      const { chromium } = await import('playwright');
      this.browser = await chromium.launch();
    }
    const context = await this.browser.newContext({ userAgent: this.userAgent, locale: 'ja-JP' });
    try {
      const page = await context.newPage();
      const response = await page.goto(url, { waitUntil: 'networkidle', timeout: TIMEOUT_MS });
      const status = response?.status() ?? 0;
      return { url: page.url(), status, html: status >= 200 && status < 300 ? await page.content() : '' };
    } finally {
      await context.close();
    }
  }
}
