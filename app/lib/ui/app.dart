import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import 'app_lock_gate.dart';
import 'home_shell.dart';
import 'pairing_screen.dart';

/// おでかけ手帳。ペアがなければ 01 ペアリング、あれば下部タブの画面。
/// アプリロックがオンなら、すべての画面の上にロック画面を重ねる。
class OdekakeApp extends StatelessWidget {
  const OdekakeApp({super.key});

  static const seed = Color(0xFFE8826B);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'おでかけ手帳',
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: seed)),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
      ),
      builder: (context, child) => AppLockGate(child: child!),
      home: const _Root(),
    );
  }
}

class _Root extends ConsumerWidget {
  const _Root();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider);
    return switch (data) {
      AsyncData(:final value) =>
        value.pair == null ? const PairingScreen() : const HomeShell(),
      AsyncError(:final error) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('データを読み込めませんでした。\n$error', textAlign: TextAlign.center),
          ),
        ),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}
