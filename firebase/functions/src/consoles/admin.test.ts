import { test } from 'node:test';
import assert from 'node:assert/strict';
import { AdminError, isAdmin, parseEventChanges, parseSourceChanges } from './admin.js';

const req = (token: Record<string, unknown> | undefined) => ({ auth: token ? ({ uid: 'u', token } as never) : undefined });

test('運営は、クレーム admin と確かめ済みのメールアドレスの両方があるときだけ', () => {
  assert.equal(isAdmin(req({ admin: true, email_verified: true })), true);
  assert.equal(isAdmin(req({ admin: true, email_verified: false })), false);
  assert.equal(isAdmin(req({ admin: 'true', email_verified: true })), false);
  assert.equal(isAdmin(req({ email_verified: true })), false);
  assert.equal(isAdmin(req(undefined)), false);
});

test('イベントの直しは、決まった項目だけを、決まった形で受け取る', () => {
  assert.deepEqual(
    parseEventChanges({ title: ' 紙と光 ', closedDates: ['2026-12-07', '2026-12-01', '2026-12-07'], priceYen: 1200, requiresReservation: null, ticketUrl: '' }),
    { title: '紙と光', closedDates: ['2026-12-01', '2026-12-07'], priceYen: 1200, requiresReservation: null, ticketUrl: null },
  );
  assert.deepEqual(parseEventChanges(undefined), {});
  for (const bad of [
    { status: 'published' }, // 状態は changes では変えない
    { reviewedAt: 'x' },
    { extracted: {} },
    { genre: 'gourmet' },
    { startsOn: '2026/12/01' },
    { priceYen: -1 },
    { priceYen: 1.5 },
    { ticketUrl: 'javascript:alert(1)' },
    { sourceUrl: '' },
    { title: 'x'.repeat(201) },
    { closedDates: 'x' },
    [],
  ]) {
    assert.throws(() => parseEventChanges(bad), AdminError, JSON.stringify(bad));
  }
});

test('巡回先の直し', () => {
  assert.deepEqual(parseSourceChanges({ name: '館', url: 'https://museum.example/ex', needsBrowser: false, autoPublish: false, termsCheckedOn: '' }), {
    name: '館', url: 'https://museum.example/ex', needsBrowser: false, autoPublish: false, detailLinkSelector: null, termsCheckedOn: null,
  });
  assert.throws(() => parseSourceChanges({ name: '館', url: 'file:///etc/passwd', needsBrowser: false, autoPublish: false }), AdminError);
  assert.throws(() => parseSourceChanges({ name: '館', url: 'https://a.example/', needsBrowser: 'yes', autoPublish: false }), AdminError);
});
