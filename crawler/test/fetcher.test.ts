import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import type { AddressInfo } from 'node:net';
import { after, before, test } from 'node:test';
import { BlockedUrlError, isPublicAddress, PoliteFetcher, RobotsDisallowedError } from '../src/fetcher.ts';

const requests: { path: string; at: number; userAgent: string | undefined }[] = [];
const server = createServer((req, res) => {
  requests.push({ path: req.url ?? '', at: Date.now(), userAgent: req.headers['user-agent'] });
  if (req.url === '/robots.txt') {
    res.end('User-agent: *\nDisallow: /private/\n');
  } else if (req.url === '/to-private') {
    res.statusCode = 302;
    res.setHeader('location', '/private/secret');
    res.end();
  } else if (req.url === '/moved') {
    res.statusCode = 301;
    res.setHeader('location', '/exhibitions/');
    res.end();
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
  const fetcher = new PoliteFetcher('odekake-crawler/0.1 (+test)', { allowPrivate: true });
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

test('リダイレクトは自分でたどり、先ごとに robots.txt とアドレスを確かめる', async () => {
  const fetcher = new PoliteFetcher('odekake-crawler/0.1 (+test)', { allowPrivate: true });
  const moved = await fetcher.fetch(`${origin}/moved`, { browser: false });
  assert.equal(moved.status, 200);
  assert.equal(moved.url, `${origin}/exhibitions/`);
  await assert.rejects(fetcher.fetch(`${origin}/to-private`, { browser: false }), RobotsDisallowedError);
  // 本番の設定では、手元・内側のアドレスは取らない (リダイレクトの先も同じ check で確かめる)
  const strict = new PoliteFetcher('odekake-crawler/0.1 (+test)');
  await assert.rejects(strict.fetch(`${origin}/exhibitions/`, { browser: false }), BlockedUrlError, '本番の設定では手元のアドレスを取らない');
  await assert.rejects(strict.fetch('file:///etc/passwd', { browser: false }), BlockedUrlError);
});

test('外でないアドレスを見分ける', () => {
  for (const a of ['127.0.0.1', '10.1.2.3', '172.20.0.1', '192.168.1.1', '169.254.169.254', '100.64.0.1', '::1', 'fd00::1', 'fe80::1', '::ffff:10.0.0.1', '0.0.0.0', 'x']) {
    assert.equal(isPublicAddress(a), false, a);
  }
  for (const a of ['8.8.8.8', '203.104.209.6', '2001:4860:4860::8888']) {
    assert.equal(isPublicAddress(a), true, a);
  }
});
