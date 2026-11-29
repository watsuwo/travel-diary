// crawler/stations/<地域>.csv の駅を Firestore の stations に書く (週末の案の設定で、出かける駅として選ぶ)。
//
//   FIREBASE_PROJECT_ID=odekake-techo node src/import-stations.ts tokyo
//
// CSV の列: id,name,kana,lat,lng (1 行目は見出し)。kana はひらがな (アプリは読みの頭で探す)。
// 同じ id は上書きする。CSV から消した駅は消さない (設定に選んだペアがいるかもしれないので、人が確かめて消す)。
import { readFileSync } from 'node:fs';
import type { Firestore } from 'firebase-admin/firestore';
import { firestore } from './firestore.ts';

export interface StationRow {
  id: string;
  name: string;
  kana: string;
  lat: number;
  lng: number;
}

/** CSV を読む。形の違う行は理由と一緒に返す (書かない)。 */
export function parseStations(csv: string): { rows: StationRow[]; errors: string[] } {
  const rows: StationRow[] = [];
  const errors: string[] = [];
  const seen = new Set<string>();
  const lines = csv.split(/\r?\n/).filter((l) => l.trim() !== '');
  for (const [i, line] of lines.slice(1).entries()) {
    const [id = '', name = '', kana = '', lat = '', lng = ''] = line.split(',').map((c) => c.trim());
    const at = { lat: Number(lat), lng: Number(lng) };
    const where = `${i + 2} 行目`;
    // 駅の ID はアプリから関数に送るので、関数と同じ形に限る (firebase/functions/src/suggestion/requests.ts)
    if (!/^[A-Za-z0-9_-]{1,64}$/.test(id)) errors.push(`${where}: ID の形が違う (${id})`);
    else if (seen.has(id)) errors.push(`${where}: ID が重なっている (${id})`);
    else if (!name) errors.push(`${where}: 名前がない`);
    else if (!/^[ぁ-ゟー]+$/.test(kana)) errors.push(`${where}: 読みがひらがなでない (${kana})`);
    else if (!(Math.abs(at.lat) <= 90 && Math.abs(at.lng) <= 180) || lat === '' || lng === '') errors.push(`${where}: 位置が読めない`);
    else {
      seen.add(id);
      rows.push({ id, name, kana, ...at });
    }
  }
  return { rows, errors };
}

export async function importStations(db: Firestore, regionId: string, rows: StationRow[]): Promise<void> {
  const writer = db.bulkWriter();
  for (const r of rows) {
    void writer.set(db.doc(`stations/${r.id}`), { name: r.name, kana: r.kana, regionId, lat: r.lat, lng: r.lng });
  }
  await writer.close();
}

if (process.argv[1]?.endsWith('import-stations.ts')) {
  const region = process.argv[2];
  if (!region) throw new Error('使い方: node src/import-stations.ts tokyo');
  const { rows, errors } = parseStations(readFileSync(new URL(`../stations/${region}.csv`, import.meta.url), 'utf8'));
  if (errors.length > 0) {
    for (const e of errors) console.error(e);
    process.exit(1);
  }
  await importStations(firestore(), region, rows);
  console.log(`駅を ${rows.length} 件書いた`);
}
