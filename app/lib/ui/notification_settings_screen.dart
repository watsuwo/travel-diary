import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/device_calendar_source.dart';
import '../data/notification_service.dart';
import '../data/notification_settings_store.dart';
import '../state/notification_controller.dart';
import '../state/app_controller.dart';
import 'section_heading.dart';
import 'settings_screen.dart';
import 'l10n.dart';

/// 設定の「通知」。種類ごとのオン・オフと、通知に中身を出すか (docs/DESIGN.md の「通知」)。
class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen> {
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    // 端末の設定で許可を変えて戻ってきたら、読み直す
    _lifecycle = AppLifecycleListener(
      onResume: () =>
          ref.read(notificationsProvider.notifier).refreshPermission(),
    );
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  static String _label(
    AppLocalizations l,
    NotificationCategory c,
    String partner,
  ) => switch (c) {
    NotificationCategory.partner => l.notificationsCategoryPartner(partner),
    NotificationCategory.planReminder => l.notificationsCategoryPlanReminder,
    NotificationCategory.makeMemory => l.notificationsCategoryMakeMemory,
    NotificationCategory.specialDays => l.notificationsCategorySpecialDays,
    NotificationCategory.questions => l.notificationsCategoryQuestions,
    NotificationCategory.weekendIdea => l.notificationsCategoryWeekendIdea,
    NotificationCategory.onThisDay => l.notificationsCategoryOnThisDay,
  };

  /// 何を・いつ知らせるか (題だけでは分からないので、どの種類にも書く)。
  static String _detail(
    AppLocalizations l,
    NotificationCategory c,
    String partner,
  ) => switch (c) {
    NotificationCategory.partner => l.notificationsCategoryPartnerDetail(
      partner,
    ),
    NotificationCategory.planReminder =>
      l.notificationsCategoryPlanReminderDetail,
    NotificationCategory.makeMemory => l.notificationsCategoryMakeMemoryDetail,
    NotificationCategory.specialDays =>
      l.notificationsCategorySpecialDaysDetail(partner),
    NotificationCategory.questions => l.notificationsCategoryQuestionsDetail(
      partner,
    ),
    NotificationCategory.weekendIdea =>
      l.notificationsCategoryWeekendIdeaDetail,
    NotificationCategory.onThisDay => l.notificationsCategoryOnThisDayDetail,
  };

  /// 種類のアイコン (ホーム・カレンダーなどで同じものを使っているもの)。
  static IconData _icon(NotificationCategory c) => switch (c) {
    NotificationCategory.partner => Icons.person_outline,
    NotificationCategory.planReminder => Icons.event_outlined,
    NotificationCategory.makeMemory => Icons.add_a_photo_outlined,
    NotificationCategory.specialDays => Icons.flag_outlined,
    NotificationCategory.questions => Icons.chat_bubble_outline,
    NotificationCategory.weekendIdea => Icons.wb_sunny_outlined,
    NotificationCategory.onThisDay => Icons.photo_library_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsProvider);
    final ctrl = ref.read(notificationsProvider.notifier);
    final l = context.l10n;
    // 相手の呼び名 (まだ加わっていなければ「相手」)
    final data = ref.watch(appControllerProvider).value;
    final pair = data?.pair;
    final partner =
        pair?.names[pair.partnerOf(data!.uid)] ?? l.placePartnerFallback;
    return Scaffold(
      appBar: AppBar(title: Text(l.notificationsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          if (state.permission == NotificationPermission.denied)
            _Banner(
              key: const Key('notifications.denied'),
              text: l.notificationsDenied,
              action: l.notificationsOpenSettings,
              // 端末の設定のこのアプリの画面 (通知のスイッチもここにある)
              onPressed: () => ref.read(calendarSourceProvider).openSettings(),
            )
          else if (state.permission == NotificationPermission.notDetermined)
            _Banner(
              key: const Key('notifications.notDetermined'),
              text: l.notificationsNotDetermined,
              action: l.notificationsEnable,
              onPressed: ctrl.requestPermission,
            ),
          // 種類ごとのスイッチと、通知の中身の出し方を、設定と同じ形 (左に丸いアイコン) の行で、白いカードに分けてのせる。
          // 行のどこを押しても切り替わる。許可がないあいだも選べる (許可したら、選んだとおりに届く)
          SectionHeading(
            l.notificationsKindsHeading,
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
          ),
          SettingsGroup([
            for (final c in NotificationCategory.values)
              SettingsRow(
                key: Key('notifications.category.${c.name}'),
                icon: _icon(c),
                title: _label(l, c, partner),
                subtitle: _detail(l, c, partner),
                onTap: () => ctrl.setCategory(c, on: !state.settings.isOn(c)),
                trailing: Switch(
                  value: state.settings.isOn(c),
                  onChanged: (on) => ctrl.setCategory(c, on: on),
                ),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              l.notificationsAlwaysNote(partner),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          SectionHeading(l.notificationsStyleHeading),
          SettingsGroup([
            SettingsRow(
              key: const Key('notifications.showContent'),
              icon: Icons.visibility_outlined,
              title: l.notificationsShowContent,
              subtitle: l.notificationsShowContentDetail,
              onTap: () => ctrl.setShowContent(on: !state.settings.showContent),
              trailing: Switch(
                value: state.settings.showContent,
                onChanged: (on) => ctrl.setShowContent(on: on),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

/// 通知がまだ届かないときの案内。設定と同じ形の行 (ベルのアイコン・説明・右に塗りのボタン) を、白いカードにのせる。
class _Banner extends StatelessWidget {
  const _Banner({
    super.key,
    required this.text,
    required this.action,
    required this.onPressed,
  });

  final String text;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      margin: const EdgeInsets.only(top: 8, bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: scheme.secondaryContainer,
              child: Icon(
                Icons.notifications_none,
                size: 20,
                color: scheme.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
            const SizedBox(width: 8),
            FilledButton(onPressed: onPressed, child: Text(action)),
          ],
        ),
      ),
    );
  }
}
