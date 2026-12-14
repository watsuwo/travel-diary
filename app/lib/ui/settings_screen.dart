import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'settings_row.dart';

import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import '../data/device_calendar_source.dart';
import '../state/app_controller.dart';
import '../state/app_lock_controller.dart';
import '../state/calendar_sync_controller.dart';
import '../state/plan_sync_controller.dart';
import 'account_screen.dart';
import 'anniversary_dialog.dart';
import 'birthday_pick.dart';
import 'calendar_pick_screen.dart';
import 'format.dart';
import '../data/notification_service.dart';
import '../state/notification_controller.dart';
import 'how_to_screen.dart';
import 'date_wheel_sheet.dart';
import 'l10n.dart';
import 'section_heading.dart';
import 'notification_settings_screen.dart';
import 'photo_key_screen.dart';
import 'plan_sync_screen.dart';
import 'text_input_dialog.dart';
import 'unpair_screen.dart';
import '../data/event_service.dart';
import '../domain/models.dart';
import '../domain/special_days.dart';
import '../state/event_controller.dart';
import 'event_settings_screen.dart';

/// 設定 (下部タブの 5 つめ)。目的ごとのまとまりに分け、どの行も同じ形にそろえる
/// (左に丸いアイコン・題・短い説明・右に › かスイッチ)。docs/DESIGN.md「設定」。
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final pair = data.pair!;
    final controller = ref.read(appControllerProvider.notifier);
    final l = context.l10n;
    final myName = pair.names[data.uid] ?? '';
    // イベントは相手が加わる前から使える (ペアの情報を使わないので)。Firebase につないだ版だけ
    final showEvents = ref.watch(eventServiceProvider) != null;
    final account = ref.watch(accountServiceProvider);
    // 好きな名前の記念日は、月日の順に並べる
    final anniversaries =
        [
          for (final d in data.specialDays)
            if (d.kind == SpecialDayKind.other) d,
        ]..sort(
          (a, b) => (a.date.month * 100 + a.date.day).compareTo(
            b.date.month * 100 + b.date.day,
          ),
        );
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          // ふたりのこと: 呼び名・付き合った日・ふたりの誕生日・記念日
          SectionHeading(l.settingsGroupPair),
          SettingsGroup([
            SettingsRow(
              icon: Icons.person_outline,
              title: l.settingsMyName,
              subtitle: myName,
              onTap: () async {
                final name = await showTextInputDialog(
                  context,
                  title: l.settingsMyName,
                  initial: myName,
                );
                if (name != null && name.isNotEmpty) {
                  await controller.updatePair(myName: name);
                }
              },
            ),
            SettingsRow(
              icon: Icons.flag_outlined,
              title: l.settingsStartedOn,
              subtitle: pair.startedOn == null
                  ? l.settingsStartedOnUnset
                  : formatDateWithYear(l, pair.startedOn!),
              onTap: () async {
                final picked = await pickDateWheel(
                  context,
                  title: l.settingsStartedOn,
                  initial: pair.startedOn ?? ref.read(clockProvider)(),
                  first: DateTime(1950),
                  last: ref.read(clockProvider)(),
                );
                if (picked != null) {
                  await controller.updatePair(startedOn: picked);
                }
              },
            ),
            // ふたりの誕生日。直せるのは自分の分だけ (相手の分は相手が直す)
            if (!pair.isUnpaired) ...[
              SettingsRow(
                key: const Key('settings.birthday.me'),
                icon: Icons.cake_outlined,
                title: l.settingsMyBirthday,
                subtitle: switch (birthdayOf(data.specialDays, data.uid)) {
                  final b? => formatBirthday(l, b.date),
                  null => l.settingsBirthdayUnset,
                },
                onTap: () => pickMyBirthday(context, ref),
              ),
              if (pair.partnerOf(data.uid) case final partner?)
                SettingsRow(
                  key: const Key('settings.birthday.partner'),
                  icon: Icons.cake_outlined,
                  title: l.specialDayBirthdayLabel(pair.names[partner] ?? ''),
                  // 相手の誕生日は相手が入れる。まだなら、押せない理由が分かるように書く
                  subtitle: switch (birthdayOf(data.specialDays, partner)) {
                    final b? => formatBirthday(l, b.date),
                    null => l.settingsPartnerBirthdayUnset(
                      pair.names[partner] ?? l.placePartnerFallback,
                    ),
                  },
                  trailing: const SizedBox.shrink(),
                ),
              // 好きな名前の記念日 (初めて会った日など)。どちらも直せる
              for (final d in anniversaries)
                SettingsRow(
                  key: Key('settings.anniversary.${d.id}'),
                  icon: Icons.celebration_outlined,
                  title: d.title,
                  subtitle: formatBirthday(l, d.date),
                  onTap: () => showAnniversaryDialog(context, editing: d),
                ),
              SettingsRow(
                key: const Key('settings.addAnniversary'),
                icon: Icons.add,
                title: l.settingsAddAnniversary,
                subtitle: l.settingsAddAnniversaryHint,
                onTap: () => showAnniversaryDialog(context),
              ),
            ],
          ]),
          // おでかけの計画: イベント・端末のカレンダー
          if (!pair.isUnpaired) ...[
            SectionHeading(l.settingsGroupPlanning),
            SettingsGroup([
              if (showEvents)
                SettingsRow(
                  key: const Key('settings.events'),
                  icon: Icons.local_activity_outlined,
                  title: l.eventsTitle,
                  subtitle: pair.eventRegion == null
                      ? l.eventsOff
                      : ref
                                .watch(eventFeedProvider)
                                .value
                                ?.labelFor(l.localeName) ??
                            '',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const EventSettingsScreen(),
                    ),
                  ),
                ),
              const _CalendarSyncTile(),
              const _PlanSyncTile(),
            ]),
          ],
          // 通知とロック
          SectionHeading(l.settingsGroupNotifications),
          SettingsGroup([
            if (!pair.isUnpaired) const _NotificationsTile(),
            const _AppLockTile(),
            // 写真の暗号化の鍵。サーバーにつないだ版だけ (端末の中だけの版は写真を上げない)
            if (controller.canJoinByCode && !pair.isUnpaired)
              _PhotoKeyTile(pairId: pair.id),
          ]),
          // アカウントとヘルプ
          SectionHeading(l.settingsGroupApp),
          SettingsGroup([
            if (account != null)
              SettingsRow(
                key: const Key('settings.account'),
                icon: Icons.account_circle_outlined,
                title: l.accountSettingsTile,
                subtitle: account.links.isEmpty
                    ? null
                    : account.links
                          .map((a) => a.email ?? a.provider.name)
                          .join(l.listSeparator),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AccountScreen(),
                  ),
                ),
              ),
            SettingsRow(
              key: const Key('settings.howTo'),
              icon: Icons.help_outline,
              title: l.howToSettingsTile,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const HowToScreen()),
              ),
            ),
          ]),
          const SizedBox(height: 24),
          // 相手がまだ加わっていないあいだは、解除するものがないので出さない。ほかから離して、赤い字で置く
          if (pair.isUnpaired || pair.isComplete)
            SettingsGroup([
              if (pair.unpairedAt case final at?)
                SettingsRow(
                  icon: Icons.link_off,
                  title: l.settingsUnpaired,
                  subtitle: l.settingsUnpairedOn(formatDateWithYear(l, at)),
                  trailing: const SizedBox.shrink(),
                )
              else
                SettingsRow(
                  key: const Key('settings.unpair'),
                  icon: Icons.link_off,
                  title: l.settingsUnpair,
                  destructive: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const UnpairScreen(),
                    ),
                  ),
                ),
            ]),
        ],
      ),
    );
  }
}

/// 設定の「通知」へ。通知を使えない版 (Firebase につないでいない) では出さない。
class _NotificationsTile extends ConsumerWidget {
  const _NotificationsTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permission = ref.watch(
      notificationsProvider.select((s) => s.permission),
    );
    if (permission == NotificationPermission.unavailable) {
      return const SizedBox.shrink();
    }
    final l = context.l10n;
    return SettingsRow(
      key: const Key('settings.notifications'),
      icon: Icons.notifications_none,
      title: l.notificationsTitle,
      subtitle: permission == NotificationPermission.denied
          ? l.notificationsDeniedShort
          : l.settingsNotificationsSubtitle,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const NotificationSettingsScreen(),
        ),
      ),
    );
  }
}

/// 端末カレンダーの読み取りのオン・オフと、読むカレンダー。この端末だけの設定。
/// オンにすると、予定のある日 (日付だけ) を相手と共有し、ふたりの空き日の提案に使う。
class _CalendarSyncTile extends ConsumerWidget {
  const _CalendarSyncTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(calendarSyncProvider.select((s) => s.enabled));
    final l = context.l10n;
    Future<void> toggle(bool on) async {
      final sync = ref.read(calendarSyncProvider.notifier);
      if (!on) {
        await sync.disable();
        return;
      }
      if (await sync.enable() || !context.mounted) return;
      // 許可を断られた (前に断っていた)。端末の設定で許可してもらう
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l.calendarSyncDenied),
          action: SnackBarAction(
            label: l.calendarSyncOpenSettings,
            onPressed: () => ref.read(calendarSourceProvider).openSettings(),
          ),
        ),
      );
    }

    return Column(
      children: [
        SettingsRow(
          key: const Key('settings.calendarSync'),
          icon: Icons.calendar_month_outlined,
          title: l.calendarSyncTitle,
          subtitle: l.calendarSyncSubtitle,
          onTap: () => toggle(!enabled),
          trailing: Switch(value: enabled, onChanged: toggle),
        ),
        if (enabled) ...[
          const Divider(height: 1, indent: 68),
          SettingsRow(
            key: const Key('settings.calendarPick'),
            icon: Icons.checklist,
            title: l.calendarPickTitle,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const CalendarPickScreen(),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 予定の同期 (07 予定の同期)。選んだカレンダーの数か「オフ」を出し、押すと選ぶ画面。この端末だけの設定。
class _PlanSyncTile extends ConsumerWidget {
  const _PlanSyncTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final count = ref.watch(
      planSyncProvider.select((s) => s.calendarIds.length),
    );
    return SettingsRow(
      key: const Key('settings.planSync'),
      icon: Icons.sync,
      title: l.planSyncTitle,
      subtitle: count == 0 ? l.planSyncOff : l.planSyncCount(count),
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const PlanSyncScreen())),
    );
  }
}

/// 写真の鍵の画面を開く。鍵がこの端末にあるかを添える。
class _PhotoKeyTile extends ConsumerWidget {
  const _PhotoKeyTile({required this.pairId});

  final String pairId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final has = ref.watch(photoKeyProvider(pairId)).value != null;
    return SettingsRow(
      key: const Key('settings.photoKey'),
      icon: Icons.key_outlined,
      title: l.photoKeyTitle,
      subtitle: has ? l.settingsPhotoKeyHave : l.settingsPhotoKeyMissing,
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const PhotoKeyScreen())),
    );
  }
}

/// アプリロックのオン・オフ。この端末だけの設定 (相手の端末には効かない)。
class _AppLockTile extends ConsumerWidget {
  const _AppLockTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(appLockProvider.select((s) => s.enabled));
    final l = context.l10n;
    Future<void> toggle(bool on) async {
      final lock = ref.read(appLockProvider.notifier);
      if (!on) {
        await lock.disable();
        return;
      }
      final result = await lock.enable(reason: l.appLockEnableReason);
      if (!context.mounted) return;
      switch (result) {
        case EnableResult.enabled:
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l.appLockEnabled)));
        case EnableResult.failed:
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l.appLockEnableFailed)));
        case EnableResult.unavailable:
          await showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(l.appLockUnavailableTitle),
              content: Text(l.appLockUnavailableBody),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(MaterialLocalizations.of(context).okButtonLabel),
                ),
              ],
            ),
          );
      }
    }

    return SettingsRow(
      key: const Key('settings.appLock'),
      icon: Icons.lock_outline,
      title: l.appLockTitle,
      subtitle: l.appLockSubtitle,
      onTap: () => toggle(!enabled),
      trailing: Switch(value: enabled, onChanged: toggle),
    );
  }
}
