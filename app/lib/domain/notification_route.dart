// 通知を押したときに開く画面。サーバー (firebase/functions/src/notify.ts の routeFor) が data.route に書く文字列を読む。
import 'busy_days.dart';

sealed class NotificationRoute {
  const NotificationRoute();

  /// 読めない文字列はホームにする (新しい版のサーバーが足した行き先など)。
  static NotificationRoute parse(String route) {
    final i = route.indexOf(':');
    final (name, arg) = i < 0
        ? (route, '')
        : (route.substring(0, i), route.substring(i + 1));
    return switch (name) {
      'places' => const PlacesRoute(),
      'place' when arg.isNotEmpty => PlaceRoute(arg),
      'calendar' => switch (parseDayKey(arg)) {
        final day? => CalendarRoute(day),
        null => const HomeRoute(),
      },
      'memory' when arg.isNotEmpty => MemoryRoute(arg),
      'plan' when arg.isNotEmpty => PlanRoute(arg),
      'events' => const EventsRoute(),
      'answer' => const AnswerRoute(),
      'questions' => const QuestionsRoute(),
      _ => const HomeRoute(),
    };
  }
}

/// ホーム (今日の質問のカード・解除のカード・書き出しもここから)。
class const HomeRoute() extends NotificationRoute;

/// 行きたい場所の一覧。
class const PlacesRoute() extends NotificationRoute;

/// 行きたい場所の詳細。
class const PlaceRoute(final String placeId) extends NotificationRoute;

/// カレンダーのその日。
class const CalendarRoute(final DateTime day) extends NotificationRoute;

/// 思い出の詳細。
class const MemoryRoute(final String memoryId) extends NotificationRoute;

/// 予定の詳細 (明日の予定・相手が入れた予定・思い出にする？の通知から)。
class const PlanRoute(final String planId) extends NotificationRoute;

/// 12 イベントの一覧 (木曜の夜の「今週末のイベント」の通知から)。
class const EventsRoute() extends NotificationRoute;

/// 今日の質問に答える (相手が答えた、の通知から)。もう答えていれば、これまでの質問。
class const AnswerRoute() extends NotificationRoute;

/// 11 これまでの質問 (お互いの答えを見られます、の通知から。いちばん上がその質問)。
class const QuestionsRoute() extends NotificationRoute;
