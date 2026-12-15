import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/refresh.dart';
import 'l10n.dart';

/// 下に引っ張って更新する (docs/DESIGN.md「引っ張って更新」)。[child] はスクロールする一覧。
/// 中身が短くても引っ張れるよう、一覧には [refreshPhysics] を付ける。
/// サーバーに届かなければ、そう知らせる (届けば何も出さない。変わったものは画面にそのまま出る)。
class PullToRefresh extends ConsumerWidget {
  const PullToRefresh({super.key, required this.child, this.enabled = true});

  final Widget child;

  /// false なら引っ張れない (写真を選んでいるときなど)。
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!enabled) return child;
    return RefreshIndicator(
      key: const Key('pullToRefresh'),
      onRefresh: () async {
        final messenger = ScaffoldMessenger.of(context);
        final offline = context.l10n.refreshOffline;
        if (await refreshAll(ref)) return;
        messenger
          ..removeCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(offline)));
      },
      child: child,
    );
  }
}

/// 中身が画面より短くても引っ張れるようにする。
const refreshPhysics = AlwaysScrollableScrollPhysics();
