import assert from 'node:assert/strict';
import { test } from 'node:test';
import { validateCandidate } from '../src/validate.ts';
import type { CandidateEvent } from '../src/types.ts';

const pageText = '企画展 秋の版画展\n会期：2026年11月1日（日）〜11月30日（月）\n休館日：11月9日';

function candidate(overrides: Partial<CandidateEvent> = {}): CandidateEvent {
  return {
    title: '秋の版画展',
    startsOn: '2026-11-01',
    endsOn: '2026-11-30',
    closedDates: ['2026-11-09'],
    hoursText: null,
    priceText: null,
    priceYen: 800,
    genre: 'art',
    requiresReservation: null,
    ticketUrl: null,
    cancelled: false,
    evidence: { title: '秋の版画展', period: '会期：2026年11月1日（日）〜11月30日（月）' },
    via: 'claude',
    ...overrides,
  };
}

const context = { today: '2026-10-29', pageText };

test('正しい抽出結果は通る', () => {
  assert.deepEqual(validateCandidate(candidate(), context), []);
});

test('会期の矛盾を落とす', () => {
  assert.match(validateCandidate(candidate({ endsOn: '2026-10-31', startsOn: '2026-11-01' }), context).join(), /終了日が開始日より前/);
  assert.match(validateCandidate(candidate({ startsOn: '2026-01-01', endsOn: '2027-06-01' }), context).join(), /1年を超える/);
  assert.match(validateCandidate(candidate({ startsOn: '2026-10-01', endsOn: '2026-10-20' }), context).join(), /過ぎている/);
  assert.match(validateCandidate(candidate({ closedDates: ['2026-12-01'] }), context).join(), /休館日/);
  assert.match(validateCandidate(candidate({ startsOn: '2026-11-31' }), context).join(), /形式が不正/);
});

test('根拠の原文が本文にない AI の結果は落とす', () => {
  const errors = validateCandidate(candidate({ evidence: { title: '秋の版画展', period: '会期：11月1日〜12月6日' } }), context);
  assert.match(errors.join(), /根拠の原文が本文にない（period）/);
});

test('空白の違いは根拠の照合で無視する', () => {
  const errors = validateCandidate(candidate({ evidence: { title: '秋の 版画展', period: '会期：2026年11月1日（日） 〜 11月30日（月）' } }), context);
  assert.deepEqual(errors, []);
});

test('JSON-LD の結果は根拠の照合をしない', () => {
  assert.deepEqual(validateCandidate(candidate({ via: 'json_ld', evidence: { title: 'x', period: 'y' } }), context), []);
});

test('AI が取り出したタイトルは、根拠のタイトルの原文の中にあること', () => {
  const errors = validateCandidate(candidate({ title: '無料で見られる展覧会' }), context);
  assert.ok(errors.includes('タイトルが根拠の原文にない'), errors.join('、'));
});
