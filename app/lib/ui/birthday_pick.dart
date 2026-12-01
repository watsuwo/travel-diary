import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/special_days.dart';
import '../state/app_controller.dart';
import 'l10n.dart';

/// 自分の誕生日を選んで登録する・直す (設定の「あなたの誕生日」と、ホームの誕生日の案内から)。
Future<void> pickMyBirthday(BuildContext context, WidgetRef ref) async {
  final data = ref.read(appControllerProvider).requireValue;
  final today = dateOnly(ref.read(clockProvider)());
  final picked = await showDatePicker(
    context: context,
    initialDate:
        birthdayOf(data.specialDays, data.uid)?.date ??
        DateTime(today.year - 25, today.month, today.day),
    firstDate: DateTime(1900),
    lastDate: today,
    helpText: context.l10n.settingsMyBirthday,
  );
  if (picked != null) {
    await ref.read(appControllerProvider.notifier).setMyBirthday(picked);
  }
}
