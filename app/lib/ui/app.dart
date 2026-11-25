import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import 'app_lock_gate.dart';
import 'home_shell.dart';
import 'l10n.dart';
import 'pairing_screen.dart';

/// おでかけ手帳。ペアがなければ 01 ペアリング、あれば下部タブの画面。
/// アプリロックがオンなら、すべての画面の上にロック画面を重ねる。
/// 言語は端末に合わせる (日本語・英語。どちらでもなければ日本語)。
class OdekakeApp extends StatelessWidget {
  const OdekakeApp({super.key, this.locale});

  static const seed = Color(0xFFE8826B);

  /// 端末の言語によらず、この言語で出す (テスト用)。null なら端末に合わせる。
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.appTitle,
      locale: locale,
      // Material・Cupertino の文言 (日付の選択・OK など) は material_ui の delegates で出す。
      // flutter_localizations の GlobalMaterialLocalizations は material_ui に移って非推奨になった
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      // 先頭の日本語が、端末の言語に合うものがないときの既定になる
      supportedLocales: AppLocalizations.supportedLocales,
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
            child: Text(
              context.l10n.loadError('$error'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}
