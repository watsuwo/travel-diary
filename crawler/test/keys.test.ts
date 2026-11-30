import assert from 'node:assert/strict';
import { test } from 'node:test';
import { dedupeKey, normalizeTitle, pageItemKey } from '../src/keys.ts';

test('表記の揺れを寄せる', () => {
  assert.equal(normalizeTitle('企画展「近代版画の１００年」'), normalizeTitle('企画展 近代版画の100年'));
});

test('詳細ページに1件だけなら main、ほかはタイトル', () => {
  assert.equal(pageItemKey('秋の版画展', true, 1), 'main');
  assert.equal(pageItemKey('秋の版画展', true, 2), '秋の版画展');
  assert.equal(pageItemKey('秋の版画展', false, 1), '秋の版画展');
});

test('タイトル・会場・会期が同じなら同じキー', () => {
  const a = dedupeKey('秋の版画展', '汐見区立美術館', '2026-11-01', '2026-11-30');
  assert.equal(a, dedupeKey('秋の 版画展', '汐見区立 美術館', '2026-11-01', '2026-11-30'));
  assert.notEqual(a, dedupeKey('秋の版画展', '汐見区立美術館', '2026-11-01', '2026-12-06'));
});
