// Gemini での取り出し (src/extract.ts)。Vertex AI は呼ばず、返事を偽物にして確かめる。
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { FinishReason } from '@google/genai';
import { EventExtractor, ExtractionError, MAX_PAGE_CHARS, type GenerateClient } from '../src/extract.ts';

const page = { url: 'https://museum.example/', text: '冬の版画展 12月1日〜12月20日', venueName: '汐見区立美術館', today: '2026-11-26' };

function client(response: object, calls: unknown[] = []): GenerateClient {
  return {
    models: {
      generateContent: async (params) => {
        calls.push(params);
        return response as never;
      },
    },
  };
}

const event = {
  title: ' 冬の版画展 ',
  starts_on: '2026-12-01',
  ends_on: '2026-12-20',
  closed_dates: ['2026-12-07'],
  hours_text: null,
  price_text: '一般 800円',
  price_yen: 800,
  genre: 'art',
  requires_reservation: null,
  ticket_url: null,
  cancelled: false,
  evidence: { title: '冬の版画展', period: '12月1日〜12月20日' },
};

test('JSON の返事を候補に直す。モデル・決まった形の JSON・本文を渡す', async () => {
  const calls: { model: string; contents: string; config: { responseMimeType: string; responseJsonSchema: unknown } }[] = [];
  const response = { text: JSON.stringify({ events: [event] }), candidates: [{ finishReason: FinishReason.STOP }] };
  const [candidate] = await new EventExtractor('gemini-test', client(response, calls)).extract(page);
  assert.deepEqual(candidate, {
    title: '冬の版画展',
    startsOn: '2026-12-01',
    endsOn: '2026-12-20',
    closedDates: ['2026-12-07'],
    hoursText: null,
    priceText: '一般 800円',
    priceYen: 800,
    genre: 'art',
    requiresReservation: null,
    ticketUrl: null,
    cancelled: false,
    evidence: { title: '冬の版画展', period: '12月1日〜12月20日' },
    via: 'ai',
  });
  assert.equal(calls[0]!.model, 'gemini-test');
  assert.equal(calls[0]!.config.responseMimeType, 'application/json');
  assert.ok(calls[0]!.config.responseJsonSchema);
  assert.ok(calls[0]!.contents.includes(page.text));
});

test('切れた・断られた・JSON でない返事は失敗にする (前回までのイベントを残し、次の巡回で取り直す)', async () => {
  const cases = [
    { text: '{"events": [', candidates: [{ finishReason: FinishReason.MAX_TOKENS }] },
    { text: '', candidates: [{ finishReason: FinishReason.SAFETY }] },
    { text: '', promptFeedback: { blockReason: 'PROHIBITED_CONTENT' } },
    { text: 'イベントはありません', candidates: [{ finishReason: FinishReason.STOP }] },
  ];
  for (const response of cases) {
    await assert.rejects(new EventExtractor('m', client(response)).extract(page), ExtractionError, JSON.stringify(response));
  }
});

test('長すぎる本文は呼ばずに失敗にする', async () => {
  const calls: unknown[] = [];
  const long = { ...page, text: 'あ'.repeat(MAX_PAGE_CHARS + 1) };
  await assert.rejects(new EventExtractor('m', client({}, calls)).extract(long), ExtractionError);
  assert.equal(calls.length, 0);
});
