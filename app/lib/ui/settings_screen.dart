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

/// 設定 (下部タブの 5 つめ)。呼び名・付き合った日・招待コード・アカウント・端末カレンダーの読み取り・アプリロック・ペアの解除。
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final pair = data.pair!;
    final controller = ref.read(appControllerProvider.notifier);
    final l = context.l10n;
    return Scaffold(
      // ふたりのこと・アプリのこと・ペアの解除を、見出しと白いカードで分ける
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          SectionHeading(l.settingsGroupPair),
          _Group([
            ListTile(
              title: Text(l.settingsMyName),
              subtitle: Text(pair.names[data.uid] ?? ''),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () async {
                final name = await showTextInputDialog(
                  context,
                  title: l.settingsMyName,
                  initial: pair.names[data.uid] ?? '',
                );
                if (name != null && name.isNotEmpty) {
                  await controller.updatePair(myName: name);
                }
              },
            ),
            ListTile(
              title: Text(l.settingsStartedOn),
              subtitle: Text(
                pair.startedOn == null
                    ? l.settingsStartedOnUnset
                    : formatDateWithYear(l, pair.startedOn!),
              ),
              trailing: const Icon(Icons.edit_outlined),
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
              ListTile(
                key: const Key('settings.specialDays'),
                title: Text(l.specialDaysTitle),
                subtitle: Text(l.specialDaysTileSubtitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SpecialDaysScreen(),
                  ),
                ),
              ),
            // 週末の案はペア向けなので、相手が加わってから (Firebase につないだ版だけ)
            if (ref.watch(weekendServiceProvider) != null &&
                pair.isComplete &&
                !pair.isUnpaired)
              ListTile(
                key: const Key('settings.weekend'),
                title: Text(l.weekendTitle),
                subtitle: Text(switch (ref
                    .watch(weekendProvider)
                    .value
                    ?.settings) {
                  WeekendSettings(active: true, :final stationName) =>
                    stationName,
                  _ => l.weekendOff,
                }),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const WeekendSettingsScreen(),
                  ),
                ),
              ),
            // 相手が加わったら、招待コードは使い終わっている (joinPair が消す)
            if (!pair.isComplete)
              ListTile(
                title: Text(l.settingsInviteCode),
                subtitle: SelectableText(pair.inviteCode),
              ),
            ListTile(
              title: Text(l.settingsPartner),
              subtitle: Text(
                pair.isComplete
                    ? pair.names[pair.partnerOf(data.uid)] ??
                          l.settingsPartnerJoined
                    : l.settingsPartnerNotJoined,
              ),
            ),
          ]),
          SectionHeading(l.settingsGroupApp),
          _Group([
            if (ref.watch(accountServiceProvider) case final account?)
              ListTile(
                key: const Key('settings.account'),
                title: Text(l.accountSettingsTile),
                subtitle: account.links.isEmpty
                    ? null
                    : Text(
                        account.links
                            .map((a) => a.email ?? a.provider.name)
                            .join(l.listSeparator),
                      ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AccountScreen(),
                  ),
                ),
              ),
            if (!pair.isUnpaired) const _NotificationsTile(),
            if (!pair.isUnpaired) const _CalendarSyncTile(),
            const _AppLockTile(),
            ListTile(
              key: const Key('settings.howTo'),
              title: Text(l.howToSettingsTile),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const HowToScreen()),
              ),
            ),
          ]),
          const SizedBox(height: 24),
          // 相手がまだ加わっていないあいだは、解除するものがないので出さない
          if (pair.isUnpaired || pair.isComplete)
            _Group([
              if (pair.unpairedAt case final at?)
                ListTile(
                  title: Text(l.settingsUnpaired),
                  subtitle: Text(
                    l.settingsUnpairedOn(formatDateWithYear(l, at)),
                  ),
                )
              else
                ListTile(
                  key: const Key('settings.unpair'),
                  title: Text(
                    l.settingsUnpair,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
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

/// 設定のまとまり。白いカードにのせる。
class _Group extends StatelessWidget {
  const _Group(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(children: children),
  );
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
    return ListTile(
      key: const Key('settings.notifications'),
      title: Text(l.notificationsTitle),
      subtitle: permission == NotificationPermission.denied
          ? Text(l.notificationsDeniedShort)
          : null,
      trailing: const Icon(Icons.chevron_right),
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
    return Column(
      children: [
        SwitchListTile(
          key: const Key('settings.calendarSync'),
          title: Text(l.calendarSyncTitle),
          subtitle: Text(l.calendarSyncSubtitle),
          value: enabled,
          onChanged: (on) async {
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
                  onPressed: () =>
                      ref.read(calendarSourceProvider).openSettings(),
                ),
              ),
            );
          },
        ),
        if (enabled)
          ListTile(
            key: const Key('settings.calendarPick'),
            contentPadding: const EdgeInsetsDirectional.only(
              start: 32,
              end: 24,
            ),
            title: Text(l.calendarPickTitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const CalendarPickScreen(),
              ),
            ),
          ),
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
    return SwitchListTile(
      key: const Key('settings.appLock'),
      title: Text(l.appLockTitle),
      subtitle: Text(l.appLockSubtitle),
      value: enabled,
      onChanged: (on) async {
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
                    child: Text(
                      MaterialLocalizations.of(context).okButtonLabel,
                    ),
                  ),
                ],
              ),
            );
        }
      },
    );
  }
}
