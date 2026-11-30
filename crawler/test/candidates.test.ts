import assert from 'node:assert/strict';
import { test } from 'node:test';
import { cancelledAt, readCandidates } from '../src/candidates.ts';
import type { EventExtractor } from '../src/extract.ts';
import type { CandidateEvent } from '../src/types.ts';

const venue = { id: 'spot', name: '汐見区立美術館', genre: 'art' as const, location: { lat: 35.68, lng: 139.8 }, area: '清澄白河' };

function fakeExtractor(events: CandidateEvent[]): EventExtractor & { calls: number } {
  const fake = {
    calls: 0,
    async extract() {
      fake.calls++;
      return events;
    },
  };
  return fake as unknown as EventExtractor & { calls: number };
}

const claudeEvent: CandidateEvent = {
  title: '秋の版画展',
  startsOn: '2026-11-01',
  endsOn: '2026-11-30',
  closedDates: [],
  hoursText: null,
  priceText: null,
  priceYen: null,
  genre: 'art',
  requiresReservation: null,
  ticketUrl: null,
  cancelled: false,
  evidence: { title: '秋の版画展', period: '11月1日〜11月30日' },
  via: 'claude',
};

test('JSON-LD があれば AI を呼ばない', async () => {
  const extractor = fakeExtractor([claudeEvent]);
  const html = `<script type="application/ld+json">{"@type":"Event","name":"朝市","startDate":"2026-11-07"}</script>`;
  const result = await readCandidates(extractor, { url: 'https://x.example/', html, text: '朝市' }, venue, '2026-10-29');
  assert.equal(extractor.calls, 0);
  assert.deepEqual(result.valid.map((e) => e.title), ['朝市']);
});

test('なければ AI で抽出し、検証で落ちたものと同じタイトルの2件目を分ける', async () => {
  const extractor = fakeExtractor([
    claudeEvent,
    { ...claudeEvent, startsOn: '2026-12-01', evidence: { title: '秋の版画展', period: '11月1日〜11月30日' } },
    { ...claudeEvent, title: '冬の写真展', evidence: { title: '冬の写真展', period: '本文にない会期' } },
  ]);
  const text = '秋の版画展 11月1日〜11月30日';
  const result = await readCandidates(extractor, { url: 'https://x.example/', html: '<p></p>', text }, venue, '2026-10-29');
  assert.equal(extractor.calls, 1);
  assert.deepEqual(result.valid.map((e) => e.title), ['秋の版画展']);
  assert.deepEqual(
    result.rejected.map((r) => r.title),
    ['秋の版画展', '冬の写真展'],
  );
});

test('中止の時刻は最初に見つけた時刻を保つ', () => {
  const at = '2026-11-05T18:00:00Z';
  assert.equal(cancelledAt({ ...claudeEvent, cancelled: true }, null, at), at);
  assert.equal(cancelledAt({ ...claudeEvent, cancelled: true }, '2026-11-01T00:00:00Z', at), '2026-11-01T00:00:00Z');
  assert.equal(cancelledAt(claudeEvent, '2026-11-01T00:00:00Z', at), null);
});
