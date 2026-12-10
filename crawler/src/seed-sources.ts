// crawler/sources/<地域>.json の巡回先と、会場の施設 (spots) を Firestore に登録する。
//
//   FIREBASE_PROJECT_ID=odekake-techo node src/seed-sources.ts tokyo
//
// 登録した巡回先は isActive = false のまま。管理画面で (読んだら termsCheckedOn も入れて)
// isActive を true にするのは人がやる (docs/event-collection.md の「巡回先」)。何度流しても、登録済みのものは変えない。
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import type { Firestore } from 'firebase-admin/firestore';
import { firestore } from './firestore.ts';
import type { Genre } from './types.ts';

export interface SourceEntry {
  name: string;
  genre: Genre;
  url: string;
  area?: string | null;
  lat: number | null;
  lng: number | null;
  needs_browser: boolean;
  robots_ok: boolean;
  reachable: boolean;
}

// 座標があり、robots.txt に止められておらず、ページが開けて、ブラウザで描かなくても読めるものだけ登録できる
// (JavaScript で描くサイトは巡回しない。docs/event-collection.md の「巡回先」)。
export function registrable(e: SourceEntry): boolean {
  return e.lat !== null && e.lng !== null && e.robots_ok && e.reachable && !e.needs_browser;
}

const shortHash = (s: string) => createHash('sha256').update(s).digest('hex').slice(0, 20);

/** 運営が登録した施設の ID (地域と名前で決まる)。 */
export const spotId = (region: string, name: string) => `curated-${shortHash(`${region}|${name}`)}`;
/** 巡回先の ID (URL で決まる)。 */
export const sourceId = (url: string) => shortHash(url);

export async function seedSources(db: Firestore, region: string, entries: SourceEntry[]) {
  let added = 0;
  const skipped: string[] = [];
  for (const e of entries) {
    if (!registrable(e)) {
      skipped.push(e.name);
      continue;
    }
    const spot = db.doc(`spots/${spotId(region, e.name)}`);
    const source = db.doc(`eventSources/${sourceId(e.url)}`);
    await db.runTransaction(async (tx) => {
      const [s, src] = await Promise.all([tx.get(spot), tx.get(source)]);
      if (!s.exists) {
        tx.create(spot, { regionId: region, source: 'curated', name: e.name, genre: e.genre, lat: e.lat, lng: e.lng, area: e.area ?? null, isTrending: false });
      }
      if (!src.exists) {
        tx.create(source, {
          regionId: region,
          name: e.name,
          url: e.url,
          spotId: spot.id,
          detailLinkSelector: null,
          autoPublish: false,
          isActive: false,
          termsCheckedOn: null,
          consecutiveFailures: 0,
          lastEventCount: null,
        });
      }
    });
    added++;
  }
  return { added, skipped };
}

if (process.argv[1]?.endsWith('seed-sources.ts')) {
  const region = process.argv[2];
  if (!region) throw new Error('使い方: node src/seed-sources.ts tokyo');
  const entries: SourceEntry[] = JSON.parse(readFileSync(new URL(`../sources/${region}.json`, import.meta.url), 'utf8'));
  const { added, skipped } = await seedSources(firestore(), region, entries);
  console.log(`登録 ${added} 件、見送り ${skipped.length} 件（座標なし、robots.txt、到達不可）: ${skipped.join('、')}`);
}
