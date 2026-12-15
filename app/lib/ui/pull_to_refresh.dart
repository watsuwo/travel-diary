import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/refresh.dart';
import 'l10n.dart';

/// 下に引っ張って更新する (docs/DESIGN.md「引っ張って更新」)。[child] はスクロールする一覧。
/// 中身が短くても引っ張れるよう、一覧には [refreshPhysics] を付ける。
///
/// 更新していることが分かるように (「更新していることを分かるようにする」):
/// - 印は端末に合わせる (iPhone は iOS 標準のくるくる)
/// - 手を離せば更新される位置まで引っ張ったら、軽く振動する
/// - 一瞬で終わっても、印は [minRefreshDuration] は出しておく
/// - うまくいけば読み上げだけ。サーバーに届かなければ、知らせを出して強めに振動する
class PullToRefresh extends ConsumerStatefulWidget {
  const PullToRefresh({
    super.key,
    required this.child,
    this.enabled = true,
    this.onDark = false,
  });

  final Widget child;

  /// 一覧のいちばん上が暗い面 (ホームの波の帯) なら true。iPhone のくるくるを明るい色にする
  /// (灰色のままだと、紺の帯に溶けて見えない)。Android の丸い印は白い円にのるので変えない。
  final bool onDark;

  /// false なら引っ張れない (写真を選んでいるときなど)。
  final bool enabled;

  @override
  ConsumerState<PullToRefresh> createState() => _PullToRefreshState();
}

/// 印を出しておく最短の時間。
const minRefreshDuration = Duration(milliseconds: 800);

/// 中身が画面より短くても引っ張れるようにする。
const refreshPhysics = AlwaysScrollableScrollPhysics();

class _PullToRefreshState extends ConsumerState<PullToRefresh> {
  /// いまの引っ張りの長さ (一覧のいちばん上から、さらに下へ引いた分)。
  double _pulled = 0;

  /// この引っ張りで、もう振動したか。
  bool _buzzed = false;

  /// 手を離せば更新される長さ。RefreshIndicator が「離せば更新」になる長さ
  /// (画面の高さ × 0.25 の 2/3。material の refresh_indicator.dart) に合わせる。
  static double _threshold(double viewport) => viewport * 0.25 / 1.5;

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    switch (n) {
      case ScrollStartNotification():
        _pulled = 0;
        _buzzed = false;
      // iPhone: 端で弾む一覧は、上に行き過ぎた分が pixels の負の値になる。下へ戻せば 0
      case ScrollUpdateNotification(dragDetails: _?):
        _pulled = (n.metrics.minScrollExtent - n.metrics.pixels).clamp(
          0,
          double.infinity,
        );
      // Android: 端で止まる一覧は、行き過ぎた分が OverscrollNotification で届く (上へ引くと負)
      case OverscrollNotification(:final overscroll, dragDetails: _?):
        _pulled = (_pulled - overscroll).clamp(0, double.infinity);
      default:
        return false;
    }
    if (!_buzzed && _pulled >= _threshold(n.metrics.viewportDimension)) {
      _buzzed = true;
      HapticFeedback.lightImpact();
    }
    return false;
  }

  Future<void> _refresh() async {
    final messenger = ScaffoldMessenger.of(context);
    final view = View.of(context);
    final l = context.l10n;
    final direction = Directionality.of(context);
    final (reached, _) = await (
      refreshAll(ref),
      Future<void>.delayed(minRefreshDuration),
    ).wait;
    if (reached) {
      await SemanticsService.sendAnnouncement(view, l.refreshDone, direction);
      return;
    }
    HapticFeedback.heavyImpact();
    messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l.refreshOffline)));
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final cupertino = switch (Theme.of(context).platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => true,
      _ => false,
    };
    return RefreshIndicator.adaptive(
      key: const Key('pullToRefresh'),
      color: widget.onDark && cupertino ? Colors.white : null,
      onRefresh: _refresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: widget.child,
      ),
    );
  }
}
