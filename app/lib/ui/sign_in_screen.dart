import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'account_provider_label.dart';

import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import 'google_logo.dart';
import 'l10n.dart';
import 'pairing_screen.dart';

/// 00 ログイン (docs/DESIGN.md「00 ログイン」)。Firebase の版で、ログインしていないときに出す。
/// Apple・Google でログインすると、そのアカウントのデータを読む (前のペアがあれば 02 ホーム、なければ 01 ペアリング)。
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  var _busy = false;

  Future<void> _signIn(AccountService service, AccountProvider p) async {
    setState(() => _busy = true);
    final outcome = await service.signInWith(p);
    // ログインできたら画面が入れ替わる (app.dart が signedInUidProvider を見ている)
    if (!mounted) return;
    setState(() => _busy = false);
    final l = context.l10n;
    final message = switch (outcome) {
      SignInOutcome.signedIn || SignInOutcome.cancelled => null,
      SignInOutcome.otherProvider => l.accountOtherProvider,
      SignInOutcome.failed => l.accountSignInFailed,
    };
    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(accountServiceProvider)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final google = GoogleButtonColors.of(context);
    final l = context.l10n;
    final textStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const WelcomePanel(),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l.signInBody,
                    style: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
                  ),
                  const SizedBox(height: 24),
                  // Apple を上に、Google と同じ大きさで置く (App Store の決まり。Android には Apple を出さない)
                  for (final p in service.available)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: switch (p) {
                        AccountProvider.apple => FilledButton.icon(
                          key: const Key('signIn.apple'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            backgroundColor: scheme.onSurface,
                            foregroundColor: scheme.surface,
                            textStyle: textStyle,
                          ),
                          icon: accountProviderMark(p),
                          label: Text(accountProviderLabel(l, p)),
                          onPressed: _busy ? null : () => _signIn(service, p),
                        ),
                        // Google の公式の配色 (白地・黒地) と標準の色の G。Apple と同じ大きさ・同じ重さで並べる
                        AccountProvider.google => OutlinedButton.icon(
                          key: const Key('signIn.google'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            textStyle: textStyle,
                            backgroundColor: google.fill,
                            foregroundColor: google.text,
                            side: BorderSide(color: google.stroke),
                          ),
                          icon: accountProviderMark(p),
                          label: Text(accountProviderLabel(l, p)),
                          onPressed: _busy ? null : () => _signIn(service, p),
                        ),
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
