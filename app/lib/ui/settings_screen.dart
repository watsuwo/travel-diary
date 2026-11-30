import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import '../data/device_calendar_source.dart';
import '../state/app_controller.dart';
import '../state/app_lock_controller.dart';
import '../state/calendar_sync_controller.dart';
import 'account_screen.dart';
import 'calendar_pick_screen.dart';
import 'format.dart';
import '../data/notification_service.dart';
import '../state/notification_controller.dart';
import 'how_to_screen.dart';
import 'l10n.dart';
import 'section_heading.dart';
import 'notification_settings_screen.dart';
import 'special_days_screen.dart';
import 'text_input_dialog.dart';
import 'unpair_screen.dart';
import '../data/weekend_service.dart';
import '../domain/weekend.dart';
import '../state/weekend_controller.dart';
import 'weekend_settings_screen.dart';

/// 設定 (下部タブの 5 つめ)。上にふたりの名前、その下を目的ごとのまとまりに分け、どの行も同じ形にそろえる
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
    final partnerName = pair.isComplete
        ? pair.names[pair.partnerOf(data.uid)] ?? l.settingsPartnerJoined
        : null;
    final showWeekend =
        ref.watch(weekendServiceProvider) != null &&
        pair.isComplete &&
        !pair.isUnpaired;
    final account = ref.watch(accountServiceProvider);
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _PairHeader(me: myName, partner: partnerName),
          // ふたりのこと: 呼び名・付き合った日・記念日
          SectionHeading(l.settingsGroupPair),
          _Group([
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
                final picked = await showDatePicker(
                  context: context,
                  initialDate: pair.startedOn ?? ref.read(clockProvider)(),
                  firstDate: DateTime(1950),
                  lastDate: ref.read(clockProvider)(),
                  helpText: l.pairingStartedOnHelp,
                );
                if (picked != null) {
                  await controller.updatePair(startedOn: picked);
                }
              },
            ),
            if (!pair.isUnpaired)
              SettingsRow(
                key: const Key('settings.specialDays'),
                icon: Icons.cake_outlined,
                title: l.specialDaysTitle,
                subtitle: l.specialDaysTileSubtitle,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SpecialDaysScreen(),
                  ),
                ),
              ),
          ]),
          // おでかけの計画: 週末の案・端末のカレンダー
          if (!pair.isUnpaired) ...[
            SectionHeading(l.settingsGroupPlanning),
            _Group([
              // 週末の案はペア向けなので、相手が加わってから (Firebase につないだ版だけ)
              if (showWeekend)
                SettingsRow(
                  key: const Key('settings.weekend'),
                  icon: Icons.wb_sunny_outlined,
                  title: l.weekendTitle,
                  subtitle: switch (ref
                      .watch(weekendProvider)
                      .value
                      ?.settings) {
                    WeekendSettings(active: true, :final stationName) =>
                      stationName,
                    _ => l.weekendOff,
                  },
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const WeekendSettingsScreen(),
                    ),
                  ),
                ),
              const _CalendarSyncTile(),
            ]),
          ],
          // 通知とロック
          SectionHeading(l.settingsGroupNotifications),
          _Group([
            if (!pair.isUnpaired) const _NotificationsTile(),
            const _AppLockTile(),
          ]),
          // アカウントとヘルプ
          SectionHeading(l.settingsGroupApp),
          _Group([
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
            _Group([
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

/// 設定のいちばん上。ふたりの名前の頭文字の丸と、「さき と けんた」。相手がまだなら、そう書く。
class _PairHeader extends StatelessWidget {
  const _PairHeader({required this.me, required this.partner});

  final String me;
  final String? partner;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget initial(String name) => CircleAvatar(
      radius: 22,
      backgroundColor: scheme.secondaryContainer,
      child: Text(
        name.isEmpty ? '?' : name.characters.first,
        style: theme.textTheme.titleMedium?.copyWith(
          color: scheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return Padding(
      key: const Key('settings.header'),
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
      child: Row(
        children: [
          SizedBox(
            width: 76,
            height: 44,
            child: Stack(
              children: [
                initial(me),
                Positioned(
                  left: 32,
                  child: partner == null
                      ? CircleAvatar(
                          radius: 22,
                          backgroundColor: scheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.person_add_alt,
                            size: 20,
                            color: scheme.onSurfaceVariant,
                          ),
                        )
                      : initial(partner!),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              partner == null
                  ? l.settingsHeaderWaiting(me)
                  : l.settingsHeaderPair(me, partner!),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 設定のまとまり。白いカードにのせ、行を線で区切る。
class _Group extends StatelessWidget {
  const _Group(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (i, c) in children.indexed) ...[
          if (i > 0) const Divider(height: 1, indent: 68),
          c,
        ],
      ],
    ),
  );
}

/// 設定の 1 行。左に丸いアイコン、題と短い説明 (2 行まで)、右に › (または [trailing])。
/// ホームの行と同じ形にそろえる。[destructive] は赤い字 (ペアの解除)。
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = destructive ? scheme.error : scheme.primary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: destructive
                  ? scheme.errorContainer
                  : scheme.secondaryContainer,
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: destructive ? scheme.error : null,
                    ),
                  ),
                  if (subtitle case final s? when s.isNotEmpty)
                    Text(
                      s,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            trailing ??
                Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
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
