import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { parseStations } from '../src/import-stations.ts';

test('駅の CSV を読み、形の違う行は書かずに理由を返す', () => {
  const { rows, errors } = parseStations(
    ['id,name,kana,lat,lng', 'kiyosumi,清澄白河,きよすみしらかわ,35.68,139.79', '../x,a,あ,1,1', 'kiyosumi,清澄白河,きよすみ,35,139', 'k2,蔵前,クラマエ,35,139', 'k3,門前仲町,もんぜんなかちょう,,'].join('\n'),
  );
  assert.deepEqual(rows, [{ id: 'kiyosumi', name: '清澄白河', kana: 'きよすみしらかわ', lat: 35.68, lng: 139.79 }]);
  assert.equal(errors.length, 4, errors.join('\n'));
});

test('リポジトリの駅の CSV は、すべて読める', () => {
  const { rows, errors } = parseStations(readFileSync(new URL('../stations/tokyo.csv', import.meta.url), 'utf8'));
  assert.deepEqual(errors, []);
  assert.ok(rows.length > 0);
});
