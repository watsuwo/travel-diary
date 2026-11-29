import assert from 'node:assert/strict';
import { test } from 'node:test';
import { dateParts, dateTime, parseDates, safeHref } from '../src/format.ts';

test('日付と曜日', () => {
  assert.deepEqual(dateParts('2026-12-05'), { label: '12月5日', weekday: '土' });
  assert.equal(dateParts('2026/12/05'), null);
  assert.equal(dateTime('2026-12-02T18:17:00Z'), '12月3日 03:17');
  assert.equal(dateTime(null), 'まだない');
});

test('休館日の入力', () => {
  assert.deepEqual(parseDates('2026-12-07、2026-12-14 x'), { dates: ['2026-12-07', '2026-12-14'], invalid: ['x'] });
});

test('リンクは http・https だけ', () => {
  assert.equal(safeHref('https://museum.example/a'), 'https://museum.example/a');
  assert.equal(safeHref('javascript:alert(1)'), undefined);
  assert.equal(safeHref('data:text/html,x'), undefined);
  assert.equal(safeHref(null), undefined);
});
