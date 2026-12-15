// 通知の設定 (docs/DESIGN.md の「通知」の「設定の「通知」」)。端末に保存し、Firebase につないだ版では
// users/{uid}.notifications にも写す (送るかどうかと文面を Cloud Functions が決めるため。相手からは見えない)。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 設定でオン・オフできる通知の種類。名前 (name) をサーバーに書く (firebase/functions/src/notify.ts と合わせる)。
enum NotificationCategory {
  /// 相手の動き (保存・予定・思い出)。
  partner,

  /// 予定の前日。
  planReminder,

  /// 予定の翌朝の「思い出にする？」。
  makeMemory,

  /// 記念日・誕生日。
  specialDays,

  /// 今日の質問。
  questions,

  /// 木曜の夜の今週末のイベント。
  weekendEvents,

  /// 1年前の今日。
  onThisDay,
}

class const NotificationSettings({
  /// 通知を受け取るか (この端末で。オフならサーバーに登録しない)。
  final bool enabled = true,

  /// 種類ごとのオン・オフ。書いていない種類はオン。
  final Map<NotificationCategory, bool> categories = const {},

  /// 通知に中身 (場所・予定・思い出の名前) を出すか。アプリロックがオンのときは、これによらず出さない。
  final bool showContent = true,

  /// ホームの「通知をオンにする？」のカードを「あとで」で閉じた回数と、最後に閉じた時刻。
  final int promptDismissals = 0,
  final DateTime? promptDismissedAt,
}) {
  bool isOn(NotificationCategory c) => categories[c] ?? true;

  NotificationSettings copyWith({
    bool? enabled,
    Map<NotificationCategory, bool>? categories,
    bool? showContent,
    int? promptDismissals,
    DateTime? promptDismissedAt,
  }) => NotificationSettings(
    enabled: enabled ?? this.enabled,
    categories: categories ?? this.categories,
    showContent: showContent ?? this.showContent,
    promptDismissals: promptDismissals ?? this.promptDismissals,
    promptDismissedAt: promptDismissedAt ?? this.promptDismissedAt,
  );

  /// サーバーに写す形 (users/{uid}.notifications)。中身を出さないかは、アプリロックも見て決める。
  Map<String, Object?> toServer({
    required String lang,
    required String timeZone,
    required bool appLock,
  }) => {
    'lang': lang,
    'timeZone': timeZone,
    'hideContent': appLock || !showContent,
    'categories': {
      for (final c in NotificationCategory.values) c.name: isOn(c),
    },
  };
}

/// 「あとで」で閉じたカードを、また出すまでの日数。
const notificationPromptSnoozeDays = 7;

/// 「あとで」で閉じたら、もう出さない回数。
const notificationPromptMaxDismissals = 2;

abstract interface class NotificationSettingsStore {
  NotificationSettings load();

  Future<void> save(NotificationSettings settings);
}

class LocalNotificationSettingsStore(final SharedPreferences _prefs)
    implements NotificationSettingsStore {
  /// 保存のキー。変えると設定が消える (pr-review 2.2)。
  static const prefix = 'settings.notifications.v1.';

  @override
  NotificationSettings load() {
    final at = _prefs.getInt('${prefix}promptDismissedAt');
    return NotificationSettings(
      enabled: _prefs.getBool('${prefix}enabled') ?? true,
      categories: {
        for (final c in NotificationCategory.values)
          c: ?_prefs.getBool('${prefix}category.${c.name}'),
      },
      showContent: _prefs.getBool('${prefix}showContent') ?? true,
      promptDismissals: _prefs.getInt('${prefix}promptDismissals') ?? 0,
      promptDismissedAt: at == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(at),
    );
  }

  @override
  Future<void> save(NotificationSettings s) async {
    await _prefs.setBool('${prefix}enabled', s.enabled);
    for (final MapEntry(:key, :value) in s.categories.entries) {
      await _prefs.setBool('${prefix}category.${key.name}', value);
    }
    await _prefs.setBool('${prefix}showContent', s.showContent);
    await _prefs.setInt('${prefix}promptDismissals', s.promptDismissals);
    if (s.promptDismissedAt case final at?) {
      await _prefs.setInt(
        '${prefix}promptDismissedAt',
        at.millisecondsSinceEpoch,
      );
    }
  }
}

/// テスト用。
class MemoryNotificationSettingsStore implements NotificationSettingsStore {
  MemoryNotificationSettingsStore([
    this.settings = const NotificationSettings(),
  ]);

  NotificationSettings settings;

  @override
  NotificationSettings load() => settings;

  @override
  Future<void> save(NotificationSettings settings) async =>
      this.settings = settings;
}

/// 保存先。main で上書きする。
final notificationSettingsStoreProvider = Provider<NotificationSettingsStore>(
  (ref) => throw UnimplementedError(
    'main で notificationSettingsStoreProvider を上書きする',
  ),
);
