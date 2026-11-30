import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { parseForecast, telop } from '../src/weather.ts';

// 2026-11-29 17 時の気象庁の東京の予報 (東京地方と東京だけに絞ったもの)
const forecast = JSON.parse(readFileSync(new URL('./fixtures/jma-130000.json', import.meta.url), 'utf8'));

test('天気のコードを短い言葉にする。知らないコードは頭の数字で決める', () => {
  assert.equal(telop('100'), '晴れ');
  assert.equal(telop('201'), 'くもり時々晴れ');
  assert.equal(telop('350'), '雨');
  assert.equal(telop(''), null);
  assert.equal(telop('900'), null);
});

test('短期予報にある日はそちらを、なければ週間予報を使い、降水確率は週間予報から取る', () => {
  const days = parseForecast(forecast, '130010', ['2026-11-30', '2026-12-05', '2026-12-06', '2026-12-31']);
  assert.deepEqual(days, [
    { date: '2026-11-30', summary: '晴れ', precipitationProbability: null },
    { date: '2026-12-05', summary: 'くもり時々晴れ', precipitationProbability: 30 },
    { date: '2026-12-06', summary: 'くもり一時雨', precipitationProbability: 50 },
  ]);
  assert.deepEqual(parseForecast(null, '130010', ['2026-12-05']), []);
  assert.deepEqual(parseForecast(forecast, '999999', ['2026-12-05']), []);
});
