import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/authenticator.dart';
import '../state/app_lock_controller.dart';
import 'l10n.dart';

/// アプリロックがオンなら、ロック中は中身を隠してロック画面を出す。
/// アプリの切り替え画面に中身が映らないよう、裏に回るときも覆いをかける。
/// MaterialApp.builder で、すべての画面 (ダイアログも含む) の上に置く。
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> {
  late final AppLifecycleListener _listener;
  var _covered = false;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onStateChange: _onStateChange);
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  void _onStateChange(AppLifecycleState s) {
    final lock = ref.read(appLockProvider.notifier);
    switch (s) {
      case AppLifecycleState.resumed:
        lock.onReturn();
        setState(() => _covered = false);
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        if (s != AppLifecycleState.inactive) lock.onLeave();
        // 本人確認の画面を出している間は覆わない (Face ID の確認でも inactive になる)
        final cover =
            ref.read(appLockProvider).enabled && !lock.isAuthenticating;
        if (cover != _covered) setState(() => _covered = cover);
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(appLockProvider.select((s) => s.locked));
    return Stack(
      fit: StackFit.expand,
      children: [
        // ロック中は描かず、読み上げ・タップの対象にもしない (画面の途中の状態は残す)
        Offstage(
          offstage: locked,
          child: TickerMode(enabled: !locked, child: widget.child),
        ),
        if (locked) const LockScreen() else if (_covered) const _Cover(),
      ],
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      key: const Key('lock.cover'),
      color: scheme.surface,
      child: Center(
        child: Icon(Icons.lock_outline, size: 48, color: scheme.primary),
      ),
    );
  }
}

/// ロック画面。「ロックを解除」で本人確認をして、成功したら中身を出す。
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  var _busy = false;
  var _failed = false;

  Future<void> _unlock() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = context.l10n;
    final result = await ref
        .read(appLockProvider.notifier)
        .unlock(reason: l.appLockUnlockReason);
    if (result == AuthResult.unavailable) {
      messenger?.showSnackBar(SnackBar(content: Text(l.lockScreenTurnedOff)));
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = result == AuthResult.failed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    return Material(
      key: const Key('lock.screen'),
      color: theme.colorScheme.surface,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 56,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(l.appTitle, style: theme.textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(l.lockScreenLocked),
                const SizedBox(height: 24),
                FilledButton.icon(
                  key: const Key('lock.unlock'),
                  onPressed: _busy ? null : _unlock,
                  icon: const Icon(Icons.fingerprint),
                  label: Text(l.lockScreenUnlock),
                ),
                if (_failed) ...[
                  const SizedBox(height: 16),
                  Text(
                    l.lockScreenFailed,
                    style: TextStyle(color: theme.colorScheme.error),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
