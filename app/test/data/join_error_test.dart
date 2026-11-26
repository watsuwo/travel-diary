import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/app_repository.dart';
import 'package:odekake_techo/data/firestore_app_repository.dart';
import 'package:odekake_techo/l10n/app_localizations_ja.dart';
import 'package:odekake_techo/ui/l10n.dart';

void main() {
  test('参加の回数の上限 (resource-exhausted) は、しばらく待つよう知らせる', () {
    final e = pairJoinErrorFromCode('resource-exhausted');
    expect(e, PairJoinError.tooManyAttempts);
    expect(pairJoinErrorMessage(AppLocalizationsJa(), e), contains('1時間ほど'));
  });
}
