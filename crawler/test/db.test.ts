import { test } from 'node:test';
import assert from 'node:assert/strict';
import { requiresReview } from '../src/db.ts';

const published = { status: 'published', reviewedAt: 't1', title: '紙と光', startsOn: '2026-11-01', endsOn: '2026-12-06', closedDates: [], priceYen: 1200, ticketUrl: null };

test('公開済みのイベントの会期・タイトル・料金が巡回で変わったら、確認待ちに戻す', () => {
  assert.equal(requiresReview(published, { endsOn: '2026-12-13' }), true);
  assert.equal(requiresReview(published, { title: '今すぐこちらへ' }), true);
  assert.equal(requiresReview(published, { priceYen: 0 }), true);
  assert.equal(requiresReview(published, { ticketUrl: 'https://evil.example/' }), true);
  assert.equal(requiresReview(published, { closedDates: [] }), false, '同じ中身');
  assert.equal(requiresReview(published, { title: '紙と光', lastSeenAt: 'x' }), false);
  // 運営が確かめて直すとき・確認待ちのイベントは戻さない
  assert.equal(requiresReview(published, { title: '紙と光 (改)', reviewedAt: 't2' }), false);
  assert.equal(requiresReview({ ...published, status: 'pending' }, { title: 'x' }), false);
});
