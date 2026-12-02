import { test } from 'node:test';
import assert from 'node:assert/strict';
import { chunks, dueTimeZones } from './scheduledNotifications.js';

test('いま 9 時・20 時の時間帯だけを選び、読めない時間帯は除く', () => {
  const now = new Date('2026-12-03T11:00:00Z'); // 東京 20 時・ロンドン 11 時・ニューヨーク 6 時
  assert.deepEqual(dueTimeZones(['Asia/Tokyo', 'Europe/London', 'America/New_York', 'Not/AZone'], now), ['Asia/Tokyo']);
  // ニューヨークの 9 時 (14:00Z)
  assert.deepEqual(dueTimeZones(['Asia/Tokyo', 'America/New_York'], new Date('2026-12-03T14:00:00Z')), ['America/New_York']);
});

test('in の問い合わせに渡すため、30 個ずつに分ける', () => {
  const xs = Array.from({ length: 65 }, (_, i) => i);
  assert.deepEqual(chunks(xs).map((c) => c.length), [30, 30, 5]);
  assert.deepEqual(chunks([]), []);
});
