// ペア解除後のデータの保存期間。サーバー側 (firebase/functions/src/retention.ts) と同じ日数・同じ計算にそろえる。

/// ペアを解除してから、データを消すまでの日数 (その間は各自が自分の投稿を書き出せる)。
const retentionDays = 30;

/// 解除した時刻から、データを消してよくなる時刻。retention.ts と同じく、ちょうど 30×24 時間後。
DateTime deletableAt(DateTime unpairedAt) =>
    unpairedAt.add(const Duration(days: retentionDays));

/// いま消してよいか。ちょうど 30 日たった時点で消してよい。
bool isDeletable(DateTime unpairedAt, DateTime now) =>
    !now.isBefore(deletableAt(unpairedAt));

/// 消すまでの残り日数 (切り上げ)。1 時間でも残っていれば 1、消してよければ 0。
int daysUntilDeletion(DateTime unpairedAt, DateTime now) {
  final left = deletableAt(unpairedAt).difference(now);
  if (left <= Duration.zero) return 0;
  const day = Duration(days: 1);
  return (left.inMicroseconds + day.inMicroseconds - 1) ~/ day.inMicroseconds;
}
