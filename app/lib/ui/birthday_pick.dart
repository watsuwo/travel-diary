import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/special_days.dart';
import '../state/app_controller.dart';
import 'date_wheel_sheet.dart';
import 'l10n.dart';

/// 自分の誕生日を選んで登録する・直す (設定の「あなたの誕生日」と、ホームの誕生日の案内から)。
Future<void> pickMyBirthday(BuildContext context, WidgetRef ref) async {
  final data = ref.read(appControllerProvider).requireValue;
  final today = dateOnly(ref.read(clockProvider)());
  final current = birthdayOf(data.specialDays, data.uid)?.date;
  final picked = await pickDateWheel(
    context,
    title: context.l10n.settingsMyBirthday,
    initial: current ?? DateTime(today.year - 25, today.month, today.day),
    first: DateTime(1900),
    last: today,
    // まだ入っていなければ、仮の日のまま「完了」を押せない (pairing_screen.dart と同じ)
    mustTurn: current == null,
  );
  if (picked != null) {
    await ref.read(appControllerProvider.notifier).setMyBirthday(picked);
  }
}
