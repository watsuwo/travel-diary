import assert from 'node:assert/strict';
import { test } from 'node:test';
import { extractJsonLdEvents, extractLinks, extractText } from '../src/html.ts';

test('本文からスクリプトとスタイルを除く', () => {
  const html = '<html><head><style>p{}</style></head><body><p>秋の　版画展</p><script>x()</script><p>11月30日まで</p></body></html>';
  assert.equal(extractText(html), '秋の 版画展\n11月30日まで');
});

test('同じホストの詳細ページへのリンクだけを集める', () => {
  const html = `
    <a class="ev" href="/exhibitions/autumn/">秋</a>
    <a class="ev" href="/exhibitions/autumn/#top">秋（重複）</a>
    <a class="ev" href="https://other.example/x">外部</a>
    <a href="/about/">選ばない</a>`;
  assert.deepEqual(extractLinks(html, 'https://museum.example/exhibitions/', 'a.ev'), [
    'https://museum.example/exhibitions/autumn/',
  ]);
});

test('JSON-LD の Event を読む', () => {
  const html = `<script type="application/ld+json">${JSON.stringify({
    '@context': 'https://schema.org',
    '@graph': [
      { '@type': 'Organization', name: '汐見区立美術館' },
      {
        '@type': 'ExhibitionEvent',
        name: '秋の版画展',
        startDate: '2026-11-01',
        endDate: '2026-11-30',
        eventStatus: 'https://schema.org/EventScheduled',
        offers: { price: '800', priceCurrency: 'JPY', url: 'https://museum.example/ticket' },
      },
      { '@type': 'MusicEvent', name: '夜の演奏会', startDate: '2026-11-07T18:00:00+09:00' },
    ],
  })}</script>`;
  const events = extractJsonLdEvents(html, 'nature');
  assert.equal(events.length, 2);
  assert.deepEqual(
    events.map((e) => [e.title, e.startsOn, e.endsOn, e.genre, e.priceYen, e.cancelled]),
    [
      ['秋の版画展', '2026-11-01', '2026-11-30', 'art', 800, false],
      ['夜の演奏会', '2026-11-07', '2026-11-07', 'music', null, false],
    ],
  );
  assert.equal(events[0]!.ticketUrl, 'https://museum.example/ticket');
});

test('時刻付きの日付は日本時間の日付にする', () => {
  const html = `<script type="application/ld+json">${JSON.stringify({
    '@type': 'Event',
    name: '朝市',
    startDate: '2026-11-07T23:30:00Z',
    eventStatus: 'EventCancelled',
  })}</script>`;
  const [event] = extractJsonLdEvents(html, 'food');
  assert.equal(event!.startsOn, '2026-11-08');
  assert.equal(event!.genre, 'food');
  assert.equal(event!.cancelled, true);
});
