// 思い出から外した写真・消した思い出の写真を、Storage から消す (思い出の文書が変わったとき)。
// アプリは手元の写真だけを消し、Storage の写真はここで消す。文書の変更がサーバーに届いてから消すので、
// 変更がルールで断られたとき (解除したあとなど) に、思い出が指したままの写真を消してしまうことがない。
// 失敗したら Cloud Functions がやり直す (retry)。もう消えている写真は飛ばすので、何度走っても同じ結果になる。
import { getApps, initializeApp } from 'firebase-admin/app';
import { getStorage } from 'firebase-admin/storage';
import { logger } from 'firebase-functions';
import { onDocumentWritten } from 'firebase-functions/v2/firestore';
import { memoryPhotoPrefix } from './accountDeletion.js';

/** 消すもの。思い出ごと消したときは置き場所 (prefix) の下を全部、外しただけなら外した写真 (files)。 */
export type PhotoCleanup = { prefix: string } | { files: string[] };

function photoList(v: unknown): string[] {
  return Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : [];
}

/**
 * 思い出の文書の前 ([before]) と後 ([after]) から、消す写真を決める。消すものがなければ null。
 * この思い出の置き場所 (pairs/{pairId}/memories/{memoryId}/) の下で、`..` などを含まない名前だけを消す
 * (photos は相手も書ける値なので、別の場所のファイルを指していても消さない)。
 */
export function photosToDelete(
  pairId: string,
  memoryId: string,
  before: Record<string, unknown> | undefined,
  after: Record<string, unknown> | undefined,
): PhotoCleanup | null {
  const prefix = memoryPhotoPrefix(pairId, memoryId);
  if (before === undefined) return null; // 作っただけ
  if (after === undefined) return { prefix };
  const kept = new Set(photoList(after.photos));
  const files = photoList(before.photos).filter((p) => {
    if (kept.has(p) || !p.startsWith(prefix)) return false;
    const name = p.slice(prefix.length);
    return name.length > 0 && !name.includes('/') && !name.includes('\\') && name !== '.' && name !== '..';
  });
  return files.length === 0 ? null : { files: [...new Set(files)] };
}

export const cleanUpMemoryPhotos = onDocumentWritten(
  { document: 'pairs/{pairId}/memories/{memoryId}', region: 'asia-northeast1', retry: true },
  async (event) => {
    const cleanup = photosToDelete(
      event.params.pairId,
      event.params.memoryId,
      event.data?.before.data(),
      event.data?.after.data(),
    );
    if (cleanup === null) return;
    if (getApps().length === 0) initializeApp();
    const bucket = getStorage().bucket();
    if ('prefix' in cleanup) {
      await bucket.deleteFiles({ prefix: cleanup.prefix });
    } else {
      await Promise.all(cleanup.files.map((f) => bucket.file(f).delete({ ignoreNotFound: true })));
    }
    logger.info('思い出の写真を Storage から消しました', 'prefix' in cleanup ? { whole: true } : { count: cleanup.files.length });
  },
);
