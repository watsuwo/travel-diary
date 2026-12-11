import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { registrable, type SourceEntry } from '../src/seed-sources.ts';
import { GENRES } from '../src/types.ts';

const dir = new URL('../sources/', import.meta.url);
for (const file of readdirSync(dir).filter((f) => f.endsWith('.json'))) {
  test(`${file} の巡回先の形式`, () => {
    const entries: SourceEntry[] = JSON.parse(readFileSync(new URL(file, dir), 'utf8'));
    const urls = new Set(entries.map((e) => e.url));
    assert.equal(urls.size, entries.length, 'URL が重複している');
    for (const e of entries) {
      assert.match(e.url, /^https:\/\//);
      assert.ok((GENRES as readonly string[]).includes(e.genre), e.name);
      if (e.lat !== null) assert.ok(e.lat > 24 && e.lat < 46 && e.lng! > 122 && e.lng! < 154, e.name);
    }
    assert.ok(entries.some(registrable));
  });
}
