// エミュレーター (demo-odekake) に、運営のテスト用のアカウントと、確かめ用の巡回先・イベントを置く。
// cd firebase && npm run emulators のあと、cd admin && npm run seed:emulator。
// 本番には向けない (エミュレーターの REST だけを呼ぶ)。
export {};
const AUTH = 'http://127.0.0.1:9099';
const FS = 'http://127.0.0.1:8080/v1/projects/demo-odekake/databases/(default)/documents';
const owner = { 'content-type': 'application/json', authorization: 'Bearer owner' };

async function post(url: string, body: unknown, method = 'POST') {
  const r = await fetch(url, { method, headers: owner, body: JSON.stringify(body) });
  if (!r.ok) throw new Error(`${url}: ${r.status} ${await r.text()}`);
  return r.json() as Promise<Record<string, unknown>>;
}

/** Firestore の REST の値の形にする。 */
function value(v: unknown): unknown {
  if (v === null) return { nullValue: null };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (typeof v === 'number') return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  if (typeof v === 'string') return { stringValue: v };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(value) } };
  return { mapValue: { fields: Object.fromEntries(Object.entries(v as object).map(([k, x]) => [k, value(x)])) } };
}
const put = (path: string, doc: Record<string, unknown>) => post(`${FS}/${path}`, { fields: (value(doc) as { mapValue: { fields: unknown } }).mapValue.fields }, 'PATCH');

const p = '/identitytoolkit.googleapis.com/v1/projects/demo-odekake';
const email = 'ops@example.com';
const found = await post(`${AUTH}${p}/accounts:lookup`, { email: [email] });
let localId = (found.users as { localId: string }[] | undefined)?.[0]?.localId;
if (!localId) localId = String((await post(`${AUTH}${p}/accounts`, { email, password: 'odekake-admin' })).localId);
await post(`${AUTH}${p}/accounts:update`, { localId, emailVerified: true, customAttributes: JSON.stringify({ admin: true }) });

const today = new Date().toISOString().slice(0, 10);
const plus = (days: number) => new Date(Date.now() + days * 86_400_000).toISOString().slice(0, 10);
await put('eventSources/seed-museum', {
  regionId: 'tokyo', name: '汐見区立美術館', url: 'https://museum.example/exhibitions/', isActive: false, termsCheckedOn: null,
  needsBrowser: false, detailLinkSelector: null, autoPublish: false, consecutiveFailures: 0, lastEventCount: 2, lastSuccessAt: `${today}T00:00:00Z`,
});
await put('events/seed-paper', {
  regionId: 'tokyo', status: 'pending', title: '紙と光', genre: 'art', venueName: '汐見区立美術館', sourceId: 'seed-museum',
  sourceUrl: 'https://museum.example/exhibitions/paper', startsOn: plus(-10), endsOn: plus(10), closedDates: [plus(4)], priceYen: 1200,
  priceText: '一般 1,200円', hoursText: '10:00〜18:00', requiresReservation: false, ticketUrl: null, lastSeenAt: `${today}T00:00:00Z`,
  extracted: { title: { value: '紙と光', evidence: '企画展「紙と光」' } },
});
await put('events/seed-winter', {
  regionId: 'tokyo', status: 'pending', title: '冬の版画', genre: 'art', venueName: '汐見区立美術館', sourceId: 'seed-museum',
  sourceUrl: 'https://museum.example/exhibitions/winter', startsOn: plus(30), endsOn: plus(60), closedDates: [], priceYen: null,
  priceText: null, hoursText: null, requiresReservation: null, ticketUrl: null, extracted: null,
});
await put('crawlRuns/seed-run', { kind: 'daily', startedAt: `${today}T18:17:00Z`, finishedAt: `${today}T18:20:00Z`, pagesFetched: 3, pagesChanged: 1, eventsExtracted: 2, failures: 1, errors: [{ where: 'https://museum.example/old', message: 'HTTP 404' }] });
console.log(`運営のテスト用のアカウント ${email} と、確かめ用の巡回先・イベントを置いた`);
