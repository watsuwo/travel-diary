// アカウントの削除で、どのペアをどう片づけるかを決める。firebase-admin に触らない純粋な関数だけを置き、単体テストする。
// 実際に消すのは deleteAccount.ts (呼び出し可能な関数)。docs/DESIGN.md「アカウントの削除」。

/** pairs/{pairId} の文書から読んだもの。 */
export interface MemberPair {
  id: string;
  members: unknown;
  unpairedAt: unknown;
}

/**
 * ペアごとの片づけ方。
 * - deletePair: 相手が加わっていない (自分だけの) ペア。写真・招待コードも含めて、すぐにすべて消す
 * - unpairAndRemoveMine: 相手がいて、まだ解除していないペア。解除してから、自分の投稿を消す
 *   (相手の投稿は、相手が書き出せるように残す。解除から 30 日後に purgeUnpairedPairs が消す)
 * - removeMine: もう解除したペア。自分の投稿だけを消す
 */
export type PairCleanup =
  | { kind: 'deletePair'; pairId: string }
  | { kind: 'unpairAndRemoveMine'; pairId: string }
  | { kind: 'removeMine'; pairId: string };

/** 文書のパスに使ってよい ID か (空・"/" を含むものは、ほかの文書を指しうる)。 */
export function isSafeId(v: unknown): v is string {
  return typeof v === 'string' && v !== '' && !v.includes('/');
}

/** [uid] が入っているペアの片づけ方。members に [uid] がないペア・ID がおかしいペアには触らない。 */
export function planCleanup(uid: string, pairs: readonly MemberPair[]): PairCleanup[] {
  const out: PairCleanup[] = [];
  for (const p of pairs) {
    if (!isSafeId(p.id) || !Array.isArray(p.members) || !p.members.includes(uid)) continue;
    const others = p.members.filter((m) => m !== uid);
    if (others.length === 0) {
      out.push({ kind: 'deletePair', pairId: p.id });
    } else if (p.unpairedAt === undefined || p.unpairedAt === null) {
      out.push({ kind: 'unpairAndRemoveMine', pairId: p.id });
    } else {
      out.push({ kind: 'removeMine', pairId: p.id });
    }
  }
  return out;
}

/**
 * ペアの下で、作った人の項目を持つコレクション (firestore.rules の author と、答えの uid)。
 * ここに挙げたものを、作った人が [uid] のものだけ消す。busy/{uid}・questions の answeredOn・places の hearts は別に片づける。
 */
export const OWN_POSTS: readonly { collection: string; field: string }[] = [
  { collection: 'places', field: 'addedBy' },
  { collection: 'plans', field: 'createdBy' },
  { collection: 'memories', field: 'createdBy' },
  { collection: 'specialDays', field: 'createdBy' },
  { collection: 'answers', field: 'uid' },
];

/** 思い出の写真の置き場所 (Storage)。storage.rules と同じ pairs/{pairId}/memories/{memoryId}/。ID がおかしいと投げる。 */
export function memoryPhotoPrefix(pairId: string, memoryId: string): string {
  if (!isSafeId(pairId) || !isSafeId(memoryId)) {
    throw new Error(`ID が正しくありません: ${JSON.stringify([pairId, memoryId])}`);
  }
  return `pairs/${pairId}/memories/${memoryId}/`;
}
