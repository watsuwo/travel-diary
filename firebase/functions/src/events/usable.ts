// アプリに出してよいイベントか (公開済みかどうかは呼ぶ側で絞る)。odekake の proposable_events と同じ決まり。

/** 収集元が、この日数のうちに巡回できていなければ、そこのイベントは出さない (サイトが変わって取れていないかもしれない)。 */
const SOURCE_FRESH_DAYS = 7;

/**
 * 中止になっておらず、収集元から消えていない (直近の巡回で見つかった) もの。
 * 運営が直接登録したもの (収集元がない) はいつも出す。[lastSuccess] は収集元の ID → 最後に巡回できた時刻 (ISO 8601)。
 */
export function usableEvent(e: Record<string, unknown>, lastSuccess: Map<string, unknown>, now: Date): boolean {
  if (e['cancelledAt'] != null) return false;
  const sourceId = e['sourceId'];
  if (typeof sourceId !== 'string') return true;
  const success = lastSuccess.get(sourceId);
  if (typeof success !== 'string') return false;
  if (now.getTime() - Date.parse(success) > SOURCE_FRESH_DAYS * 86_400_000) return false;
  return typeof e['lastSeenAt'] === 'string' && e['lastSeenAt'] >= success;
}
