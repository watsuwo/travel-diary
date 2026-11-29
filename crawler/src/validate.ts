import { daysBetween, isIsoDate } from './dates.ts';
import { GENRES, type CandidateEvent } from './types.ts';

// 会期の長さの上限。常設展などはイベントとして扱わない。
const MAX_PERIOD_DAYS = 366;

function normalizeForSearch(text: string): string {
  return text.normalize('NFKC').replace(/\s+/g, '');
}

// 保存してよいかを確かめ、だめな理由を返す。空なら保存してよい。
export function validateCandidate(
  candidate: CandidateEvent,
  context: { today: string; pageText: string },
): string[] {
  const errors: string[] = [];
  const { startsOn, endsOn } = candidate;

  if (candidate.title.trim() === '') errors.push('タイトルが空');
  if (!isIsoDate(startsOn) || !isIsoDate(endsOn)) {
    errors.push(`日付の形式が不正（${startsOn} / ${endsOn}）`);
  } else {
    if (endsOn < startsOn) errors.push('終了日が開始日より前');
    if (daysBetween(startsOn, endsOn) > MAX_PERIOD_DAYS) errors.push('会期が1年を超える');
    if (endsOn < context.today) errors.push('終了日が過ぎている');
    for (const closed of candidate.closedDates) {
      if (!isIsoDate(closed) || closed < startsOn || closed > endsOn) {
        errors.push(`休館日が会期の外か不正（${closed}）`);
      }
    }
  }
  if (!GENRES.includes(candidate.genre)) errors.push(`ジャンルが不正（${candidate.genre}）`);
  if (candidate.priceYen !== null && (!Number.isInteger(candidate.priceYen) || candidate.priceYen < 0)) {
    errors.push(`料金が不正（${candidate.priceYen}）`);
  }
  if (candidate.ticketUrl !== null && !/^https?:\/\//.test(candidate.ticketUrl)) {
    errors.push(`チケットの URL が不正（${candidate.ticketUrl}）`);
  }

  // AI の抽出結果は、根拠の原文が本文にあることを確かめる。
  if (candidate.via === 'claude') {
    // タイトルは、根拠のタイトルの原文の中にあること (本文にない言葉をタイトルにさせない)
    if (!normalizeForSearch(candidate.evidence.title).includes(normalizeForSearch(candidate.title))) {
      errors.push('タイトルが根拠の原文にない');
    }
    const page = normalizeForSearch(context.pageText);
    for (const [field, quote] of Object.entries(candidate.evidence)) {
      if (quote.trim() === '' || !page.includes(normalizeForSearch(quote))) {
        errors.push(`根拠の原文が本文にない（${field}）`);
      }
    }
  }
  return errors;
}
