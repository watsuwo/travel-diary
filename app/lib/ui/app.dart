import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import '../state/app_controller.dart';
import 'app_lock_gate.dart';
import 'home_shell.dart';
import 'intro_screen.dart';
import 'l10n.dart';
import 'pairing_screen.dart';
import 'sign_in_screen.dart';
import 'theme.dart';

/// 「お出かけ」。Firebase の版でログインしていなければ 00 ログイン。ペアがなければ 01 ペアリング、あれば下部タブの画面。
/// アプリロックがオンなら、すべての画面の上にロック画面を重ねる。
/// 言語は端末に合わせる (日本語・英語。どちらでもなければ日本語)。
class OdekakeApp extends StatelessWidget {
  const OdekakeApp({super.key, this.locale});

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
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      builder: (context, child) => AppLockGate(child: child!),
      home: const _Root(),
    );
  }
}

class _Root extends ConsumerWidget {
  const _Root();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Firebase の版は、はじめに Apple・Google でログインする (docs/DESIGN.md「00 ログイン」)
    if (ref.watch(accountServiceProvider) != null) {
      switch (ref.watch(signedInUidProvider)) {
        case AsyncData(value: null) || AsyncError():
          return const SignInScreen();
        case AsyncData():
          break;
        default:
          // ログインを確かめているあいだは、何も出さない面にする (01 がちらっと出ないように)
          return const Scaffold(body: SizedBox.shrink());
      }
    }
    final data = ref.watch(appControllerProvider);
    return switch (data) {
      AsyncData(:final value) =>
        value.pair == null
            ? const PairingScreen()
            // ペアリングの直後だけ、ホームの前に使い方を見せる
            : ref.watch(introPendingProvider)
            ? const IntroScreen()
            : const HomeShell(),
      // 行き止まりにしない。圏外などで読めなかったら、もう一度読み込めるようにする (docs/DESIGN.md「使いやすさ」)
      AsyncError(:final error) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.l10n.loadError, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                // 例外の中身は、問い合わせのときに伝えられるよう、小さく薄く添える (選んでコピーできる)
                SelectableText(
                  '$error',
                  key: const Key('load.detail'),
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('load.retry'),
                  onPressed: () => ref.invalidate(appControllerProvider),
                  child: Text(context.l10n.loadRetry),
                ),
              ],
            ),
          ),
        ),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}
