// ペア解除から 30 日たったペアを選ぶ処理。firebase-admin に触らない純粋な関数だけを置き、単体テストする。
// 実際に消すのは purgeUnpairedPairs.ts (定期実行)。
import { RETENTION_DAYS, isDeletable } from './retention.js';

/** 一度の実行で消すペアの上限。多すぎるときは翌日の実行に回す (1 回の実行時間と課金を抑える)。 */
export const PURGE_BATCH_SIZE = 100;

/** これより前に解除したペアは消してよい。Firestore の where に使う。 */
export function deletionCutoff(now: Date): Date {
  return new Date(now.getTime() - RETENTION_DAYS * 24 * 60 * 60 * 1000);
}

/** Firestore の pairs の文書から読んだもの。unpairedAt がない (解除していない) ペアは null。 */
export interface PairSummary {
  id: string;
  unpairedAt: Date | null;
}

/**
 * 消すペアの ID。解除していないペア・30 日たっていないペアは消さない。
 * where で絞ったあとも、念のためここでもう一度確かめる (ほかの形の値が混じっても消しすぎない)。
 */
export function pairsToDelete(pairs: readonly PairSummary[], now: Date): string[] {
  return pairs
    .filter((p) => p.unpairedAt !== null && isDeletable(p.unpairedAt, now))
    .map((p) => p.id);
}

/**
 * そのペアの写真の置き場所 (Storage)。storage.rules と同じ pairs/{pairId}/。
 * ID が空・"/" を含むと、ほかのペアの写真まで消しうるので投げる。
 */
export function storagePrefix(pairId: string): string {
  if (pairId === '' || pairId.includes('/')) {
    throw new Error(`ペアの ID が正しくありません: ${JSON.stringify(pairId)}`);
  }
  return `pairs/${pairId}/`;
}
