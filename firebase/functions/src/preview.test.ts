import { test } from 'node:test';
import assert from 'node:assert/strict';
import { fetchPreview } from './fetchPlacePreview.js';
import {
  PreviewError,
  googleMapsLocation,
  toLocation,
  charsetOf,
  decodeEntities,
  extractPreview,
  googleMapsPlaceName,
  isPublicAddress,
  parsePreviewRequest,
  stripTabelogArea,
  MAX_TAG_LENGTH,
  metaTags,
  readTitle,
} from './preview.js';

const fails = (fn: () => unknown, code: string) =>
  assert.throws(fn, (e: unknown) => e instanceof PreviewError && e.code === code);

test('http・https の URL だけを受け付け、前後の空白は除く', () => {
  assert.equal(parsePreviewRequest({ url: ' https://tabelog.com/tokyo/A1/ ' }).href, 'https://tabelog.com/tokyo/A1/');
  assert.equal(parsePreviewRequest({ url: 'http://example.com' }).hostname, 'example.com');
  for (const url of ['ftp://example.com', 'file:///etc/passwd', 'javascript:alert(1)', 'example.com', '', ' ']) {
    fails(() => parsePreviewRequest({ url }), 'invalid-argument');
  }
  fails(() => parsePreviewRequest(undefined), 'invalid-argument');
  fails(() => parsePreviewRequest({ url: 123 }), 'invalid-argument');
  fails(() => parsePreviewRequest({ url: `https://example.com/${'a'.repeat(2048)}` }), 'invalid-argument');
});

test('ポート・ID を含む URL と、公開されていない IP の URL は断る', () => {
  for (const url of [
    'https://example.com:8443/',
    'https://user:pass@example.com/',
    'http://127.0.0.1/',
    'http://169.254.169.254/computeMetadata/v1/',
    'http://10.0.0.1/',
    'http://192.168.1.1/',
    'http://[::1]/',
    'http://[::ffff:127.0.0.1]/',
    'http://[fd00::1]/',
    'http://0x7f000001/', // URL として 127.0.0.1 に直される
  ]) {
    fails(() => parsePreviewRequest({ url }), 'invalid-argument');
  }
  assert.doesNotThrow(() => parsePreviewRequest({ url: 'http://8.8.8.8/' }));
});

test('公開された IP かどうか', () => {
  for (const ip of ['8.8.8.8', '142.250.196.110', '2001:4860:4860::8888']) {
    assert.equal(isPublicAddress(ip), true, ip);
  }
  for (const ip of ['127.0.0.1', '10.1.2.3', '172.16.0.1', '172.31.255.255', '192.168.0.1', '169.254.169.254', '100.64.0.1', '0.0.0.0', '::1', '::', 'fe80::1', 'fc00::1', '::ffff:10.0.0.1', 'example.com']) {
    assert.equal(isPublicAddress(ip), false, ip);
  }
});

test('og:title を名前にし、後ろに付いたサイト名は除く', () => {
  const html = `<html><head>
    <meta property="og:site_name" content="食べログ">
    <meta property="og:title" content="喫茶 ふたり (渋谷/喫茶店) - 食べログ">
    <title>ちがう題名</title></head></html>`;
  assert.deepEqual(extractPreview(html, new URL('https://tabelog.com/x')), {
    // 食べログの「(エリア/ジャンル)」も除く
    title: '喫茶 ふたり',
    siteName: '食べログ',
    location: null,
  });
});

test('食べログの題名の「(エリア/ジャンル)」は、食べログのページで、括弧の中に「/」があるときだけ除く', () => {
  const tabelog = new URL('https://tabelog.com/kumamoto/A4301/A430101/43001251/');
  assert.equal(stripTabelogArea('相撲寿司大砲部屋 (辛島町/寿司)', tabelog), '相撲寿司大砲部屋');
  assert.equal(stripTabelogArea('喫茶 ふたり（渋谷/喫茶店、カフェ）', tabelog), '喫茶 ふたり');
  assert.equal(stripTabelogArea('ビストロ (本店)', tabelog), 'ビストロ (本店)');
  assert.equal(stripTabelogArea('(渋谷/喫茶店)', tabelog), '(渋谷/喫茶店)');
  assert.equal(stripTabelogArea('海辺 (逗子/カフェ)', new URL('https://example.com/')), '海辺 (逗子/カフェ)');
  assert.equal(stripTabelogArea('海辺 (逗子/カフェ)', new URL('https://s.tabelog.com/x')), '海辺');
});

test('og:title がなければ twitter:title、それもなければ title を使う', () => {
  const u = new URL('https://example.com/');
  assert.equal(extractPreview(`<meta name="twitter:title" content="海の見えるカフェ">`, u).title, '海の見えるカフェ');
  assert.equal(extractPreview(`<title>\n  山の  宿\n</title>`, u).title, '山の 宿');
  assert.deepEqual(extractPreview(`<p>なにもない</p>`, u), { title: null, siteName: null, location: null });
});

test('サイト名だけの題名 (ログインしないと見えないページ) は名前にしない', () => {
  const u = new URL('https://www.instagram.com/p/x/');
  assert.equal(extractPreview('<meta property="og:title" content="Instagram">', u).title, null);
  assert.equal(extractPreview('<meta property="og:site_name" content="ほぼ日"><title>ほぼ日</title>', u).title, null);
  assert.equal(extractPreview('<title>Instagram のカフェ特集</title>', u).title, 'Instagram のカフェ特集');
});

test('属性の順番・引用符の違いと、文字参照を読む', () => {
  const html = `<meta content='Caf&eacute; &amp; Bar &#x1F370; &#12354;' property=og:title>`;
  // &eacute; は知らない名前なのでそのまま残す
  assert.equal(extractPreview(html, new URL('https://example.com/')).title, 'Caf&eacute; & Bar 🍰 あ');
});

test('Google マップの場所の URL からは、URL の中の名前を使う', () => {
  const url = new URL('https://www.google.com/maps/place/%E5%96%AB%E8%8C%B6+%E3%81%B5%E3%81%9F%E3%82%8A/@35.6,139.7,17z');
  assert.equal(googleMapsPlaceName(url), '喫茶 ふたり');
  assert.equal(extractPreview('<meta property="og:title" content="Google マップ">', url).title, '喫茶 ふたり');
  assert.equal(googleMapsPlaceName(new URL('https://www.google.com/maps/@35.6,139.7,17z')), null);
  assert.equal(googleMapsPlaceName(new URL('https://evil.example/maps/place/x')), null);
  assert.equal(googleMapsPlaceName(new URL('https://google.com.evil.example/maps/place/x')), null);
});

test('文字コードは Content-Type、なければ meta、なければ UTF-8', () => {
  const sjisMeta = new TextEncoder().encode('<meta charset="Shift_JIS">');
  assert.equal(charsetOf('text/html; charset=EUC-JP', sjisMeta), 'euc-jp');
  assert.equal(charsetOf('text/html', sjisMeta), 'shift_jis');
  assert.equal(charsetOf(undefined, new Uint8Array()), 'utf-8');
  assert.equal(charsetOf('text/html; charset=no-such-charset', new Uint8Array()), 'utf-8');
});

test('文字参照のうち範囲外のものはそのまま', () => {
  assert.equal(decodeEntities('&#0;&#x110000;&lt;'), '&#0;&#x110000;<');
});

test('名前を引いた先が手元 (localhost) なら取りに行かない', async () => {
  await assert.rejects(
    fetchPreview(new URL('http://localhost/')),
    (e: unknown) => e instanceof PreviewError && e.code === 'invalid-argument',
  );
});

test('Google マップの URL の緯度経度。場所の座標 (!3d!4d) を地図の中心 (@) より先に使う', () => {
  const place = new URL(
    'https://www.google.com/maps/place/%E6%9D%B1%E4%BA%AC%E3%82%BF%E3%83%AF%E3%83%BC/@35.6585805,139.7428579,17z/data=!3m1!4b1!4m6!3m5!1s0x0:0x0!8m2!3d35.6585805!4d139.7454329',
  );
  assert.deepEqual(googleMapsLocation(place), { lat: 35.6585805, lng: 139.7454329 });
  assert.deepEqual(googleMapsLocation(new URL('https://www.google.com/maps/@35.1,139.2,15z')), { lat: 35.1, lng: 139.2 });
  assert.deepEqual(googleMapsLocation(new URL('https://maps.google.com/maps?q=35.5,139.5')), { lat: 35.5, lng: 139.5 });
  assert.equal(googleMapsLocation(new URL('https://www.google.com/search?q=35.5,139.5')), null);
  assert.equal(googleMapsLocation(new URL('https://evil.example/maps/@35.1,139.2,15z')), null);
  assert.deepEqual(extractPreview('', place).location, { lat: 35.6585805, lng: 139.7454329 });
});

test('meta タグと JSON-LD の緯度経度を読む', () => {
  const u = new URL('https://example.com/');
  assert.deepEqual(
    extractPreview('<meta property="place:location:latitude" content="35.1"><meta property="place:location:longitude" content="139.2">', u).location,
    { lat: 35.1, lng: 139.2 },
  );
  assert.deepEqual(extractPreview('<meta name="geo.position" content="35.3;139.4">', u).location, { lat: 35.3, lng: 139.4 });
  assert.deepEqual(extractPreview('<meta name="ICBM" content="35.5, 139.6">', u).location, { lat: 35.5, lng: 139.6 });
  assert.deepEqual(
    extractPreview('<script type="application/ld+json">{"geo":{"@type":"GeoCoordinates","latitude":35.67273120872231,"longitude":139.76922080429665}}</script>', u).location,
    { lat: 35.67273120872231, lng: 139.76922080429665 },
  );
});

test('範囲の外・0,0・数でない緯度経度は使わない', () => {
  assert.equal(toLocation(91, 0), null);
  assert.equal(toLocation(0, 181), null);
  assert.equal(toLocation(0, 0), null);
  assert.equal(toLocation('abc', '1'), null);
  assert.equal(toLocation(undefined, undefined), null);
  assert.deepEqual(toLocation('-33.8', '151.2'), { lat: -33.8, lng: 151.2 });
});

test('長い 1 つのタグや閉じないタグでも、すぐに読み終える (正規表現の後戻りで固まらない)', () => {
  const url = new URL('https://example.com/');
  const pages = [
    `<meta ${'a'.repeat(524_000)}>`,
    '<meta '.repeat(80_000),
    '<title>'.repeat(70_000),
    `<meta property="og:title" content="${'x'.repeat(524_000)}">`,
  ];
  for (const html of pages) {
    const started = Date.now();
    extractPreview(html, url);
    assert.ok(Date.now() - started < 1000, `時間がかかりすぎた (${html.slice(0, 20)}…)`);
  }
});

test('meta タグと title は、大文字・小文字や metadata タグがあっても読める。長すぎるタグは読まない', () => {
  assert.deepEqual([...metaTags('<metadata x="1"><META property="a" content="b"><meta name=c content=d>')], [
    '<META property="a" content="b">',
    '<meta name=c content=d>',
  ]);
  assert.equal(readTitle('<head><TITLE lang="ja">カフェ</TITLE>'), 'カフェ');
  assert.equal(readTitle('<title>閉じない'), undefined);
  assert.equal([...metaTags(`<meta content="${'x'.repeat(MAX_TAG_LENGTH)}"><meta name=a content=b>`)].length, 1);
  assert.equal(
    extractPreview('<html><head><title>İstanbul Café</title></head>', new URL('https://example.com/')).title,
    'İstanbul Café',
  );
});
