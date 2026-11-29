import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import type { AddressInfo } from 'node:net';
import { after, before, test } from 'node:test';
import { PoliteFetcher, RobotsDisallowedError } from '../src/fetcher.ts';

const requests: { path: string; at: number; userAgent: string | undefined }[] = [];
const server = createServer((req, res) => {
  requests.push({ path: req.url ?? '', at: Date.now(), userAgent: req.headers['user-agent'] });
  if (req.url === '/robots.txt') {
    res.end('User-agent: *\nDisallow: /private/\n');
  } else if (req.url === '/gone') {
    res.statusCode = 404;
    res.end('not found');
  } else {
    res.setHeader('content-type', 'text/html; charset=utf-8');
    res.end('<p>秋の版画展</p>');
  }
});
let origin = '';

before(async () => {
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  origin = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
});
after(() => server.close());

test('robots.txt に従い、同じホストへは1秒以上空けて取得する', async () => {
  const fetcher = new PoliteFetcher('odekake-crawler/0.1 (+test)');
  const page = await fetcher.fetch(`${origin}/exhibitions/`, { browser: false });
  assert.equal(page.status, 200);
  assert.match(page.html, /秋の版画展/);

  const gone = await fetcher.fetch(`${origin}/gone`, { browser: false });
  assert.equal(gone.status, 404);
  assert.equal(gone.html, '');

  await assert.rejects(fetcher.fetch(`${origin}/private/a`, { browser: false }), RobotsDisallowedError);

  const pages = requests.filter((r) => r.path !== '/robots.txt');
  assert.equal(requests.filter((r) => r.path === '/robots.txt').length, 1);
  assert.equal(pages.length, 2);
  assert.ok(pages[1]!.at - pages[0]!.at >= 950);
  assert.equal(pages[0]!.userAgent, 'odekake-crawler/0.1 (+test)');
});
