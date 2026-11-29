// ブラウザ (Playwright) の通信をすべて通す、手元の中継 (HTTP プロキシ)。
// つなぐ先の名前は、ここで引いたアドレスを確かめてから、そのアドレスにつなぐ。ブラウザは名前を引かないので、
// 画像・スクリプト・リダイレクト・WebSocket のどれでも、確かめたあとに向き先を内側へ替える手口 (DNS rebinding) が効かない。
import http from 'node:http';
import net, { isIP, type AddressInfo, type LookupFunction } from 'node:net';

/** つないでよいポート。ふだんのウェブだけ (内側のサービスのポートを探らせない)。 */
const PORTS = new Set([80, 443]);

export interface EgressProxy {
  /** ブラウザに渡す URL (http://127.0.0.1:<port>)。 */
  url: string;
  close(): Promise<void>;
}

/** つなぐ先の決まり。[lookup] と [allowAddress] がないときは、どこにでもつなぐ (テストだけ)。 */
export interface EgressRules {
  /** 名前をインターネットのアドレスだけに引く。 */
  lookup?: LookupFunction;
  /** IP を直接書いた先 (名前引きを通らない) につないでよいか。 */
  allowAddress?: (ip: string) => boolean;
  /** 80・443 番でなくてもつなぐ。手元のサーバーで確かめるテストのときだけ true にする。 */
  anyPort?: boolean;
}

/** 中継を手元に立てる。 */
export async function startEgressProxy(rules: EgressRules): Promise<EgressProxy> {
  const { lookup, allowAddress } = rules;
  const portAllowed = (port: number) => rules.anyPort || PORTS.has(port);
  // IP を直接書いた先は、Node が名前引き (lookup) を呼ばないので、ここで確かめる
  const hostAllowed = (host: string) => isIP(host) === 0 || !allowAddress || allowAddress(host);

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
    const host = target.hostname.replace(/^\[|\]$/g, '');
    if (target.protocol !== 'http:' || !portAllowed(port) || !hostAllowed(host)) {
      res.writeHead(403).end();
      return;
    }
    const headers = { ...req.headers };
    delete headers['proxy-connection'];
    delete headers['proxy-authorization'];
    const upstream = http.request(
      { host, port, path: target.pathname + target.search, method: req.method, headers, lookup },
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
    if (!match || !portAllowed(port) || !hostAllowed(match[1]!)) {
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
