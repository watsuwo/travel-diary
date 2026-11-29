// 呼べる回数の上限 (レート制限)。アプリを通さず関数を直接呼ばれても (App-to-Backend 攻撃。docs/security.md)、
// 招待コードの総当たりや、URL の読み取りの使いすぎができないようにする。
// Firestore を読み書きする部分は limits.ts。ここは時刻と回数だけで決める (テストしやすいように)。

/** ひとつの窓 (since からの windowMs のあいだ) に数えた回数。 */
export interface Window {
  count: number;
  /** 窓を始めた時刻 (ミリ秒)。 */
  since: number;
}

export interface Limit {
  /** 窓のあいだに許す回数。 */
  max: number;
  windowMs: number;
}

const HOUR = 60 * 60 * 1000;

/** 招待コードで参加に失敗した回数 (コードの総当たりを防ぐ)。ログインした人ごとと、送り元の IP ごと。 */
export const JOIN_FAILURES_PER_USER: Limit = { max: 10, windowMs: HOUR };
export const JOIN_FAILURES_PER_IP: Limit = { max: 50, windowMs: HOUR };

/** URL の読み取りを呼んだ回数 (外のサイトへの踏み台・費用の使いすぎを防ぐ)。ログインした人ごと。 */
export const PREVIEWS_PER_USER: Limit = { max: 60, windowMs: HOUR };

/**
 * 週末の案の設定を保存した回数。保存すると、その週の案がまだなければ作る (地域の店とイベントを全部読む) ので、
 * 何回でも呼んで読み取りの費用をかさませられないようにする。ログインした人ごと。
 */
export const WEEKEND_SAVES_PER_USER: Limit = { max: 20, windowMs: HOUR };

/** 管理画面の関数を呼んだ回数 (運営のアカウントが盗まれても、読み取りの費用をかさませすぎないように)。運営ごと。 */
export const ADMIN_CALLS_PER_USER: Limit = { max: 600, windowMs: HOUR };

/** 保存してあった値を窓として読む。形が違えば、まだ数えていないことにする。 */
export function toWindow(raw: unknown): Window | null {
  const w = raw as Partial<Window> | null | undefined;
  return typeof w?.count === 'number' && typeof w?.since === 'number' ? { count: w.count, since: w.since } : null;
}

/** いまの窓 (古くなっていれば、なかったことにする。時計がずれて未来から始まった窓も使わない)。 */
function current(raw: unknown, now: number, limit: Limit): Window | null {
  const w = toWindow(raw);
  return w !== null && now >= w.since && now - w.since < limit.windowMs ? w : null;
}

/** 上限に達しているか。 */
export function isLimited(raw: unknown, now: number, limit: Limit): boolean {
  return (current(raw, now, limit)?.count ?? 0) >= limit.max;
}

/** 1 回数えたあとの窓。 */
export function counted(raw: unknown, now: number, limit: Limit): Window {
  const w = current(raw, now, limit);
  return w === null ? { count: 1, since: now } : { count: w.count + 1, since: w.since };
}
