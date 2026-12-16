// 思い出の写真を足す・消すときの進み具合 (docs/DESIGN.md「10 思い出の写真: 足す・消すときの進み具合」)。
// 思い出ごとに、いまの状態を 1 つにまとめる (準備・送っている・送れない・削除している・送り終わった・削除した)。
// 送っているかは写真の置き場所 (PhotoStore.uploads) から、準備と削除は画面から知らせてもらう。
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/photo_store.dart';
import 'app_controller.dart';

enum PhotoActivityKind {
  /// 選んだ写真を縮めて、アプリのフォルダに写している (写真がまだ並んでいない)。
  preparing,

  /// 写真を送っている。
  sending,

  /// 送れていない写真がある (圏外など)。インターネットにつながったら送る。
  stalled,

  /// 消したことを、サーバーに伝えている。
  deleting,

  /// 消したことを、しばらくサーバーに伝えられていない (圏外など)。
  deleteStalled,

  /// 全部送り終わった (3 秒だけ)。
  sent,

  /// 消したことがサーバーに届いた (3 秒だけ)。
  deleted,
}

/// 1 つの思い出の写真の、いまの状態。
class const PhotoActivity({
  required final PhotoActivityKind kind,

  /// 送った・送れていない・消した枚数。
  final int count = 0,

  /// 送っているときの、送った枚数と全部の枚数と線の進み具合。
  final int done = 0,
  final int total = 0,
  final double fraction = 0,
}) {
  @override
  bool operator ==(Object other) =>
      other is PhotoActivity &&
      other.kind == kind &&
      other.count == count &&
      other.done == done &&
      other.total == total &&
      other.fraction == fraction;

  @override
  int get hashCode => Object.hash(kind, count, done, total, fraction);

  @override
  String toString() => 'PhotoActivity($kind, $count, $done / $total)';
}

/// 「送りました」「削除しました」を出しておく時間。
const photoActivityDoneDuration = Duration(seconds: 3);

/// 「削除しています」を出しておく短い時間 (一瞬で終わっても、何かが起きたと目で見えるように)。
const photoActivityMinBusy = Duration(milliseconds: 800);

/// サーバーに届かないまま、この時間がたったら「インターネットにつながったら、相手の端末からも消えます。」にする。
const photoActivityDeleteStall = Duration(seconds: 5);

final photoActivityProvider =
    NotifierProvider<PhotoActivityController, Map<String, PhotoActivity>>(
      PhotoActivityController.new,
    );

class _Delete {
  _Delete(this.count);
  final int count;
  var kind = PhotoActivityKind.deleting;
  Timer? timer;
}

class PhotoActivityController extends Notifier<Map<String, PhotoActivity>> {
  /// 思い出の ID → 準備している回数 (続けて足したときに、先に終わったほうで消さないように数える)。
  final _preparing = <String, int>{};
  final _deletes = <String, _Delete>{};

  /// 思い出の ID → 送り終わった枚数 (3 秒だけ)。
  final _sent = <String, int>{};
  final _sentTimers = <String, Timer>{};
  var _uploads = const <String, PhotoUploadProgress>{};

  @override
  Map<String, PhotoActivity> build() {
    final uploads = ref.watch(photoStoreProvider).uploads;
    _uploads = uploads.value;
    void onUploads() => _onUploads(uploads.value);
    uploads.addListener(onUploads);
    ref.onDispose(() {
      uploads.removeListener(onUploads);
      for (final t in _sentTimers.values) {
        t.cancel();
      }
      for (final d in _deletes.values) {
        d.timer?.cancel();
      }
    });
    return _compute();
  }

  /// 写真を準備しはじめる。返した関数を呼ぶと終わる (写真が並んだとき・何も選ばなかったとき)。
  VoidCallback startPreparing(String memoryId) {
    _preparing.update(memoryId, (n) => n + 1, ifAbsent: () => 1);
    _publish();
    var ended = false;
    return () {
      if (ended) return;
      ended = true;
      final n = (_preparing[memoryId] ?? 1) - 1;
      if (n <= 0) {
        _preparing.remove(memoryId);
      } else {
        _preparing[memoryId] = n;
      }
      _publish();
    };
  }

  /// [count] 枚を消したことを、[write] (サーバーへの書き込み) が終わるまで「削除しています」で知らせる。
  /// 終わったら「削除しました」を 3 秒出す。書き込みが失敗したら、知らせを消して失敗を返す。
  Future<void> trackDelete(
    String memoryId,
    int count,
    Future<void> write,
  ) async {
    _deletes[memoryId]?.timer?.cancel();
    final d = _Delete(count);
    _deletes[memoryId] = d;
    _publish();
    final started = DateTime.now();
    d.timer = Timer(photoActivityDeleteStall, () {
      d.kind = PhotoActivityKind.deleteStalled;
      _publish();
    });
    try {
      await write;
    } on Object {
      d.timer?.cancel();
      if (_deletes[memoryId] == d) _deletes.remove(memoryId);
      _publish();
      rethrow;
    }
    d.timer?.cancel();
    if (_deletes[memoryId] != d) return; // 続けて消した。あとのほうが知らせる
    void done() {
      d.kind = PhotoActivityKind.deleted;
      _publish();
      d.timer = Timer(photoActivityDoneDuration, () {
        if (_deletes[memoryId] == d) _deletes.remove(memoryId);
        _publish();
      });
    }

    final left = photoActivityMinBusy - DateTime.now().difference(started);
    if (left > Duration.zero && d.kind == PhotoActivityKind.deleting) {
      d.timer = Timer(left, done);
    } else {
      done();
    }
  }

  void _onUploads(Map<String, PhotoUploadProgress> next) {
    for (final MapEntry(key: id, value: n) in next.entries) {
      final before = _uploads[id];
      if (n.remaining == 0 &&
          n.done > 0 &&
          before != null &&
          before.remaining > 0) {
        _sent[id] = n.done;
        _sentTimers[id]?.cancel();
        _sentTimers[id] = Timer(photoActivityDoneDuration, () {
          _sent.remove(id);
          _sentTimers.remove(id);
          _publish();
        });
      }
    }
    _uploads = next;
    _publish();
  }

  void _publish() {
    final next = _compute();
    if (!mapEquals(next, state)) state = next;
  }

  Map<String, PhotoActivity> _compute() {
    final ids = {
      ..._preparing.keys,
      ..._uploads.keys,
      ..._deletes.keys,
      ..._sent.keys,
    };
    return {for (final id in ids) id: ?_activityOf(id)};
  }

  PhotoActivity? _activityOf(String id) {
    final up = _uploads[id];
    final del = _deletes[id];
    if (_preparing.containsKey(id)) {
      return const PhotoActivity(kind: PhotoActivityKind.preparing);
    }
    if (up != null && up.remaining > 0) {
      return up.stalled
          ? PhotoActivity(kind: PhotoActivityKind.stalled, count: up.remaining)
          : PhotoActivity(
              kind: PhotoActivityKind.sending,
              done: up.done,
              total: up.total,
              fraction: up.fraction,
            );
    }
    if (del != null) return PhotoActivity(kind: del.kind, count: del.count);
    if (_sent[id] case final n?) {
      return PhotoActivity(kind: PhotoActivityKind.sent, count: n);
    }
    return null;
  }
}
