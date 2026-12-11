import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'format.dart';
import 'l10n.dart';

// 場所・予定・思い出を、確かめてから消す。詳細の画面のごみ箱と、一覧の行の長押し (2026-12-11) から使う。
// 消したら true。

/// 長押しで消すときの合図。押したことが指で分かるよう、短く震わせる。
void longPressFeedback() => HapticFeedback.mediumImpact();

/// 行きたい場所を消す。予定に入れていれば、予定は残ることも書く (場所と一緒に消えるのか分からないので)。
Future<bool> confirmDeletePlace(
  BuildContext context,
  WidgetRef ref,
  Place place,
) async {
  final l = context.l10n;
  final controller = ref.read(appControllerProvider.notifier);
  final plans = [
    for (final p in ref.read(appControllerProvider).value?.plans ?? <Plan>[])
      if (p.placeIds.contains(place.id)) p,
  ];
  if (!await confirmDelete(
    context,
    title: l.placeDeleteTitle(place.name),
    body: switch (plans) {
      [] => l.placeDeleteConfirm,
      [final only] => l.placeDeleteConfirmPlan(formatDate(l, only.date)),
      _ => l.placeDeleteConfirmPlans(plans.length),
    },
  )) {
    return false;
  }
  await controller.deletePlace(place.id);
  return true;
}

/// 予定を消す。
Future<bool> confirmDeletePlan(
  BuildContext context,
  WidgetRef ref,
  Plan plan,
) async {
  final l = context.l10n;
  final controller = ref.read(appControllerProvider.notifier);
  if (!await confirmDelete(
    context,
    title: l.calendarDeletePlanTitle(plan.title),
    body: l.calendarDeletePlanConfirm,
  )) {
    return false;
  }
  await controller.deletePlan(plan.id);
  return true;
}

/// 思い出を消す。
Future<bool> confirmDeleteMemory(
  BuildContext context,
  WidgetRef ref,
  Memory memory,
) async {
  final l = context.l10n;
  final controller = ref.read(appControllerProvider.notifier);
  if (!await confirmDelete(
    context,
    title: l.memoryDeleteTitle(memory.title),
    body: l.memoryDeleteConfirm,
  )) {
    return false;
  }
  await controller.deleteMemory(memory.id);
  return true;
}
