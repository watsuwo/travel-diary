/** ペアを解除してから、データを消すまでの日数 (その間は各自が自分の投稿を書き出せる)。 */
export const RETENTION_DAYS = 30;

/** ペアを解除した時刻から、データを消してよくなる時刻を返す。 */
export function deletableAt(unpairedAt: Date): Date {
  return new Date(unpairedAt.getTime() + RETENTION_DAYS * 24 * 60 * 60 * 1000);
}

/** いま消してよいか。ちょうど 30 日たった時点で消してよい。 */
export function isDeletable(unpairedAt: Date, now: Date): boolean {
  return now.getTime() >= deletableAt(unpairedAt).getTime();
}
