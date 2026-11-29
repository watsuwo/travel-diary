// ブラウザ (Playwright) の通信をすべて通す、手元の中継 (HTTP プロキシ)。
// つなぐ先の名前は、ここで引いたアドレスを確かめてから、そのアドレスにつなぐ。ブラウザは名前を引かないので、
// 画像・スクリプト・リダイレクト・WebSocket のどれでも、確かめたあとに向き先を内側へ替える手口 (DNS rebinding) が効かない。
import http from 'node:http';
import net, { type AddressInfo, type LookupFunction } from 'node:net';

/** つないでよいポート。ふだんのウェブだけ (内側のサービスのポートを探らせない)。 */
const PORTS = new Set([80, 443]);

export interface EgressProxy {
  /** ブラウザに渡す URL (http://127.0.0.1:<port>)。 */
  url: string;
  close(): Promise<void>;
}

/**
 * 中継を手元に立てる。[lookup] は、インターネットのアドレスだけを返す名前引き。
 * [anyPort] は、手元のサーバーで確かめるテストのときだけ true にする。
 */
export async function startEgressProxy(lookup: LookupFunction | undefined, options: { anyPort?: boolean } = {}): Promise<EgressProxy> {
  const portAllowed = (port: number) => options.anyPort || PORTS.has(port);

  const server = http.createServer((req, res) => {
    // http: のページは、絶対 URL で頼まれる
    let target: URL;
    try {
      target = new URL(req.url ?? '');
    } catch {
      res.writeHead(400).end();
      return;
    }
    const port = Number(target.port || 80);
    if (target.protocol !== 'http:' || !portAllowed(port)) {
      res.writeHead(403).end();
      return;
    }
    const headers = { ...req.headers };
    delete headers['proxy-connection'];
    delete headers['proxy-authorization'];
    const upstream = http.request(
      { host: target.hostname.replace(/^\[|\]$/g, ''), port, path: target.pathname + target.search, method: req.method, headers, lookup },
      (response) => {
        res.writeHead(response.statusCode ?? 502, response.headers);
        response.pipe(res);
      },
    );
    upstream.on('error', () => {
      if (!res.headersSent) res.writeHead(403);
      res.end();
    });
    req.pipe(upstream);
  });

  // https: と wss: は CONNECT でトンネルを頼まれる
  server.on('connect', (req: http.IncomingMessage, client: net.Socket, head: Buffer) => {
    const match = /^\[?([^\]]+?)\]?:(\d+)$/.exec(req.url ?? '');
    const port = Number(match?.[2]);
    if (!match || !portAllowed(port)) {
      client.end('HTTP/1.1 403 Forbidden\r\n\r\n');
      return;
    }
    const upstream = net.connect({ host: match[1]!, port, lookup });
    upstream.once('connect', () => {
      client.write('HTTP/1.1 200 Connection Established\r\n\r\n');
      if (head.length > 0) upstream.write(head);
      upstream.pipe(client);
      client.pipe(upstream);
    });
    upstream.on('error', () => client.end('HTTP/1.1 403 Forbidden\r\n\r\n'));
    client.on('error', () => upstream.destroy());
  });

  // 中継をはさまない ws: のアップグレードは通さない
  server.on('upgrade', (_req, socket: net.Socket) => socket.destroy());

  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address() as AddressInfo;
  return {
    url: `http://127.0.0.1:${port}`,
    close: () =>
      new Promise<void>((resolve) => {
        server.closeAllConnections();
        server.close(() => resolve());
      }),
  };
}
