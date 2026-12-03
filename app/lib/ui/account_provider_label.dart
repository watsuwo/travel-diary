// ログインの方法 (Apple・Google) の文言と印。ログインの画面とアカウントの画面で使う。
import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import 'google_logo.dart';
import 'l10n.dart';

/// Apple・Google のボタンの文言。
String accountProviderLabel(AppLocalizations l, AccountProvider p) =>
    switch (p) {
      AccountProvider.apple => l.accountContinueWithApple,
      AccountProvider.google => l.accountContinueWithGoogle,
    };

/// ログインのボタンの印。Apple は Material のアイコン、Google は公式の G。
Widget accountProviderMark(AccountProvider p) => switch (p) {
  AccountProvider.apple => const Icon(Icons.apple, size: 20),
  AccountProvider.google => const GoogleLogo(),
};
