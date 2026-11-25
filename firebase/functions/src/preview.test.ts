import { test } from 'node:test';
import assert from 'node:assert/strict';
import { fetchPreview } from './fetchPlacePreview.js';
import {
  PreviewError,
  charsetOf,
  decodeEntities,
  extractPreview,
  googleMapsPlaceName,
  isPublicAddress,
  parsePreviewRequest,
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
    title: '喫茶 ふたり (渋谷/喫茶店)',
    siteName: '食べログ',
  });
});

test('og:title がなければ twitter:title、それもなければ title を使う', () => {
  const u = new URL('https://example.com/');
  assert.equal(extractPreview(`<meta name="twitter:title" content="海の見えるカフェ">`, u).title, '海の見えるカフェ');
  assert.equal(extractPreview(`<title>\n  山の  宿\n</title>`, u).title, '山の 宿');
  assert.deepEqual(extractPreview(`<p>なにもない</p>`, u), { title: null, siteName: null });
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
