import assert from 'node:assert/strict';
import http from 'node:http';
import type { AddressInfo } from 'node:net';
import { after, before, test } from 'node:test';
import { startEgressProxy, type EgressProxy } from '../src/egress-proxy.ts';
import { isPublicAddress, publicOnlyLookup } from '../src/fetcher.ts';

const server = http.createServer((_req, res) => res.end('ok'));
let port = 0;
before(async () => {
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  port = (server.address() as AddressInfo).port;
});
after(() => server.close());

/** 中継に、絶対 URL で http: のページを頼む。 */
function viaProxy(proxy: EgressProxy, url: string): Promise<{ status: number; body: string }> {
  const p = new URL(proxy.url);
  return new Promise((resolve, reject) => {
    http
      .get({ host: p.hostname, port: p.port, path: url, headers: { host: new URL(url).host } }, (res) => {
        let body = '';
        res.on('data', (c) => (body += c));
        res.on('end', () => resolve({ status: res.statusCode ?? 0, body }));
      })
      .on('error', reject);
  });
}

/** 中継に、CONNECT でトンネルを頼む。返り値は中継の返事の状態。 */
function connect(proxy: EgressProxy, authority: string): Promise<number> {
  const p = new URL(proxy.url);
  return new Promise((resolve, reject) => {
    const req = http.request({ host: p.hostname, port: p.port, method: 'CONNECT', path: authority });
    req.on('connect', (res, socket) => {
      socket.destroy();
      resolve(res.statusCode ?? 0);
    });
    req.on('error', reject);
    req.end();
  });
}

test('本番の設定の中継は、手元・内側のアドレスと、ふだんのウェブでないポートにつながない', async () => {
  const proxy = await startEgressProxy({ lookup: publicOnlyLookup, allowAddress: isPublicAddress });
  // ポートだけゆるめた中継: 手元で待っているサーバーでも、アドレスで断る (つながらないから断れた、にしない)
  const anyPort = await startEgressProxy({ lookup: publicOnlyLookup, allowAddress: isPublicAddress, anyPort: true });
  try {
    assert.equal((await viaProxy(anyPort, `http://127.0.0.1:${port}/`)).status, 403, 'IP を直接書いた手元のアドレス');
    assert.equal((await viaProxy(anyPort, `http://localhost:${port}/`)).status, 403, '名前を引くと手元になる');
    assert.equal(await connect(anyPort, `127.0.0.1:${port}`), 403);
    assert.equal(await connect(anyPort, `[::ffff:127.0.0.1]:${port}`), 403);
    assert.equal(await connect(anyPort, `localhost:${port}`), 403);
    assert.equal((await viaProxy(proxy, `http://127.0.0.1:${port}/`)).status, 403, 'ポートが違う');
    assert.equal((await viaProxy(proxy, 'http://127.0.0.1/')).status, 403, '手元のアドレス');
    assert.equal((await viaProxy(proxy, 'http://localhost/')).status, 403, '名前を引くと手元になる');
    assert.equal(await connect(proxy, '127.0.0.1:443'), 403);
    assert.equal(await connect(proxy, '169.254.169.254:80'), 403);
    assert.equal(await connect(proxy, `127.0.0.1:${port}`), 403);
  } finally {
    await proxy.close();
    await anyPort.close();
  }
});

test('テストの設定の中継は、手元のサーバーにつなぐ (http: とトンネルの両方)', async () => {
  const proxy = await startEgressProxy({ anyPort: true });
  try {
    assert.deepEqual(await viaProxy(proxy, `http://127.0.0.1:${port}/`), { status: 200, body: 'ok' });
    assert.equal(await connect(proxy, `127.0.0.1:${port}`), 200);
  } finally {
    await proxy.close();
  }
});
