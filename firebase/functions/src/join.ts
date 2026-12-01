// 招待コードでペアに加わる (joinPair) の判定。Firestore を読み書きする部分は index.ts。
// ペアの members はアプリから変えられない (firestore.rules) ので、加わる処理はここで行う。

/** 招待コードの形。アプリの newInviteCode (app/lib/domain/ids.dart) と合わせる。読み間違えやすい 0/O・1/I/L を使わない。 */
export const INVITE_CODE = /^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{10}$/;

/**
 * 招待コードが使える期間 (作ってから)。漏れたコードや、総当たりで当てられるコードがいつまでも残らないように。
 * 過ぎたら、招待した人がアプリで新しいコードを発行する。アプリの inviteCodeLifetime (app/lib/domain/models.dart) と合わせる。
 */
export const INVITE_TTL_MS = 24 * 60 * 60 * 1000;

/** 呼び名の長さの上限。 */
export const MAX_NAME_LENGTH = 40;

/** アプリに返すエラーのコード。アプリは app/lib/data/firestore_app_repository.dart の pairJoinErrorFromCode で読む。 */
export type JoinErrorCode =
  | 'invalid-argument' // コード・呼び名の形が違う
  | 'not-found' // コードが見つからない
  | 'failed-precondition' // 相手のペアがもう 2 人そろっている
  | 'permission-denied' // 招待コードの有効期限が切れている (INVITE_TTL_MS)
  | 'already-exists'; // 自分がもう別のペアに入っている

export class JoinError extends Error {
  constructor(
    readonly code: JoinErrorCode,
    message: string,
  ) {
    super(message);
  }
}

export interface JoinRequest {
  code: string;
  name: string;
}

/** アプリから届いた値を確かめる。コードは前後の空白を除いて大文字にそろえる。 */
export function parseJoinRequest(data: unknown): JoinRequest {
  const d = (data ?? {}) as Record<string, unknown>;
  if (typeof d.code !== 'string' || typeof d.name !== 'string') {
    throw new JoinError('invalid-argument', 'code と name が要る');
  }
  // 5 文字ずつの区切り (ABCDE-FGHJK) と空白は除く
  const code = d.code.toUpperCase().replace(/[\s\-ー－]/g, '');
  const name = d.name.trim();
  if (!INVITE_CODE.test(code)) {
    throw new JoinError('invalid-argument', '招待コードの形が違う');
  }
  if (name.length === 0 || name.length > MAX_NAME_LENGTH) {
    throw new JoinError('invalid-argument', `呼び名は 1〜${MAX_NAME_LENGTH} 文字`);
  }
  return { code, name };
}

/** 判定に使う、いまの文書の中身 (ないものは undefined)。 */
export interface JoinState {
  uid: string;
  /** 入力された招待コード。 */
  code: string;
  /** invites/{code} */
  invite: { pairId?: unknown } | undefined;
  /** invites/{code} を作った時刻 (Firestore が付ける文書の作成時刻。アプリからは書き換えられない)。 */
  inviteCreatedAt: Date | undefined;
  /** いまの時刻。 */
  now: Date;
  /** pairs/{pairId} */
  pair: { members?: unknown; unpairedAt?: unknown; inviteCode?: unknown } | undefined;
  /** users/{uid} */
  user: { pairId?: unknown } | undefined;
  /**
   * 呼んだ人が members に入っている、解除していないペアの ID (pairs を members で検索した結果)。
   * users/{uid}.pairId は本人が書き換えられるので、それだけを信じない (docs/security.md)
   */
  activePairIds?: readonly string[];
}

export type JoinDecision =
  /** members に加え、users/{uid} にペアを書き、招待コードを消す。 */
  | { kind: 'join'; pairId: string }
  /** もう加わっている (同じ呼び出しのやり直し)。users/{uid} だけを書き直す。 */
  | { kind: 'already-member'; pairId: string };

/** 加わってよいかを決める。だめなら JoinError。 */
export function decideJoin({ uid, code, invite, inviteCreatedAt, now, pair, user, activePairIds = [] }: JoinState): JoinDecision {
  const pairId = invite?.pairId;
  if (typeof pairId !== 'string' || pair === undefined) {
    throw new JoinError('not-found', '招待コードが見つからない');
  }
  // 発行し直す前の古いコード (消しそこねて残っていても使えない)
  if (pair.inviteCode !== code) {
    throw new JoinError('not-found', 'もう使われていない招待コード');
  }
  // 解除したペアには加われない (30 日後に消える。使われなかった招待コードが残っていることがある)
  if (pair.unpairedAt !== undefined && pair.unpairedAt !== null) {
    throw new JoinError('not-found', '解除されたペア');
  }
  const members = Array.isArray(pair.members) ? pair.members : [];
  if (members.includes(uid)) {
    return { kind: 'already-member', pairId };
  }
  if (inviteCreatedAt === undefined || now.getTime() - inviteCreatedAt.getTime() > INVITE_TTL_MS) {
    throw new JoinError('permission-denied', '招待コードの有効期限が切れている');
  }
  if ((typeof user?.pairId === 'string' && user.pairId !== pairId) || activePairIds.some((id) => id !== pairId)) {
    throw new JoinError('already-exists', 'もう別のペアに入っている');
  }
  if (members.length !== 1) {
    throw new JoinError('failed-precondition', 'このペアはもう 2 人そろっている');
  }
  return { kind: 'join', pairId };
}
