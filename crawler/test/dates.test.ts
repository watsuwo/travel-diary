import assert from 'node:assert/strict';
import { test } from 'node:test';
import { addDays, daysBetween, isIsoDate, todayInTokyo, upcomingSaturday } from '../src/dates.ts';

test('日本時間の日付を返す', () => {
  // UTC では 10/29 15:30、日本時間では 10/30 0:30。
  assert.equal(todayInTokyo(new Date('2026-10-29T15:30:00Z')), '2026-10-30');
});

test('存在しない日付は不正とみなす', () => {
  assert.equal(isIsoDate('2026-02-28'), true);
  assert.equal(isIsoDate('2026-02-30'), false);
  assert.equal(isIsoDate('2026/02/28'), false);
});

test('次の週末の土曜日', () => {
  assert.equal(upcomingSaturday('2026-10-29'), '2026-10-31'); // 木曜
  assert.equal(upcomingSaturday('2026-10-31'), '2026-10-31'); // 土曜はその日
  assert.equal(upcomingSaturday('2026-11-01'), '2026-11-07'); // 日曜は翌週
});

test('日付の加減と差', () => {
  assert.equal(addDays('2026-12-31', 1), '2027-01-01');
  assert.equal(daysBetween('2026-10-01', '2026-10-31'), 30);
});
