// 通知の許可のカード・設定の「通知」・通知を押したときの画面 (docs/DESIGN.md の「通知」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/notification_service.dart';
import 'package:odekake_techo/data/notification_settings_store.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/notification_route.dart';
import 'package:odekake_techo/ui/memory_detail_screen.dart';
import 'package:odekake_techo/ui/place_detail_screen.dart';
import 'package:odekake_techo/ui/plan_detail_screen.dart';
import 'package:odekake_techo/ui/question_screen.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

const prompt = Key('home.notificationPrompt');

/// ホームのやることの行のボタンを押す。行は今日の質問・これからより下にあるので、見えるところまで送ってから押す。
Future<void> tapHomeRow(WidgetTester t, Key key) async {
  await t.scrollUntilVisible(
    find.byKey(key),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await t.drag(find.byType(Scrollable).first, const Offset(0, -200));
  await t.pumpAndSettle();
  await t.tap(find.byKey(key));
}

Future<void> openNotificationSettings(WidgetTester t) async {
  await openTab(t, '設定');
  await t.pumpAndSettle();
  await t.scrollUntilVisible(
    find.byKey(const Key('settings.notifications')),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await t.ensureVisible(find.byKey(const Key('settings.notifications')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('settings.notifications')));
  await t.pumpAndSettle();
}

void main() {
  group('通知の許可のカード', () {
    testWidgets('相手がまだいないときは出さず、加わったら出す', (t) async {
      final service = FakeNotificationService();
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: MemoryAppRepository(seededData()),
            notifications: service,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(prompt), findsNothing);

      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: MemoryAppRepository(seededData(withPartner: true)),
            notifications: service,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(prompt), findsOneWidget);
      expect(find.text('けんたが保存したら通知する？'), findsOneWidget);
      // カードを出しただけでは、システムの許可のダイアログは出さない
      expect(service.requests, 0);
    });

    testWidgets('「オンにする」で許可を求め、この端末と設定をサーバーに登録する', (t) async {
      final service = FakeNotificationService();
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: MemoryAppRepository(seededData(withPartner: true)),
            notifications: service,
          ),
        ),
      );
      await t.pumpAndSettle();
      await tapHomeRow(t, const Key('home.notificationPrompt.enable'));
      await t.pumpAndSettle();

      expect(service.requests, 1);
      expect(find.byKey(prompt), findsNothing);
      expect(service.registered.last, {
        'lang': 'ja',
        'timeZone': 'Asia/Tokyo',
        'hideContent': false,
        'categories': {
          for (final c in NotificationCategory.values) c.name: true,
        },
      });
    });

    testWidgets('「あとで」で閉じたら 7 日は出さず、2 回閉じたらもう出さない', (t) async {
      final service = FakeNotificationService();
      final store = MemoryNotificationSettingsStore();
      Future<void> open(DateTime now) async {
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(
          testApp(
            testOverrides(
              repo: MemoryAppRepository(seededData(withPartner: true)),
              notifications: service,
              notificationSettings: store,
              now: now,
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      await open(DateTime(2024, 5, 1, 10));
      await tapHomeRow(t, const Key('home.notificationPrompt.later'));
      await t.pumpAndSettle();
      expect(find.byKey(prompt), findsNothing);
      expect(service.requests, 0);

      await open(DateTime(2024, 5, 7, 10));
      expect(find.byKey(prompt), findsNothing, reason: '6 日後');
      await open(DateTime(2024, 5, 8, 10));
      expect(find.byKey(prompt), findsOneWidget, reason: '7 日後');
      await tapHomeRow(t, const Key('home.notificationPrompt.later'));
      await t.pumpAndSettle();

      await open(DateTime(2024, 6, 1, 10));
      expect(find.byKey(prompt), findsNothing, reason: '2 回閉じた');
    });

    testWidgets('もう許可しているか断ったあとは出さない', (t) async {
      for (final p in [
        NotificationPermission.granted,
        NotificationPermission.denied,
      ]) {
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(
          testApp(
            testOverrides(
              repo: MemoryAppRepository(seededData(withPartner: true)),
              notifications: FakeNotificationService(current: p),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byKey(prompt), findsNothing, reason: '$p');
      }
    });
  });

  group('設定の「通知」', () {
    testWidgets('通知を使えない版 (Firebase につないでいない) では、項目を出さない', (t) async {
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: MemoryAppRepository(seededData(withPartner: true)),
          ),
        ),
      );
      await t.pumpAndSettle();
      await openTab(t, '設定');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('settings.notifications')), findsNothing);
    });

    testWidgets('種類をオフにすると、端末に保存し、サーバーにも写す', (t) async {
      final service = FakeNotificationService(
        current: NotificationPermission.granted,
      );
      final store = MemoryNotificationSettingsStore();
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: MemoryAppRepository(seededData(withPartner: true)),
            notifications: service,
            notificationSettings: store,
          ),
        ),
      );
      await t.pumpAndSettle();
      await openNotificationSettings(t);

      await t.tap(find.byKey(const Key('notifications.category.partner')));
      await t.pumpAndSettle();
      expect(store.settings.isOn(NotificationCategory.partner), isFalse);
      final categories =
          service.registered.last['categories']! as Map<String, Object?>;
      expect(categories['partner'], isFalse);
      expect(categories['questions'], isTrue);
    });

    testWidgets('通知を受け取るをオフにすると、登録を消し、種類を押せなくし、起動しても登録しない', (t) async {
      final service = FakeNotificationService(
        current: NotificationPermission.granted,
      );
      final store = MemoryNotificationSettingsStore();
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: MemoryAppRepository(seededData(withPartner: true)),
            notifications: service,
            notificationSettings: store,
          ),
        ),
      );
      await t.pumpAndSettle();
      await openNotificationSettings(t);
      final before = service.registered.length;

      await t.tap(find.byKey(const Key('notifications.enabled')));
      await t.pumpAndSettle();
      expect(store.settings.enabled, isFalse);
      expect(service.unregistered, 1);
      // 種類のスイッチは押せない (押しても変わらず、サーバーにも写さない)
      final partner = find.byKey(const Key('notifications.category.partner'));
      await t.tap(partner);
      await t.pumpAndSettle();
      expect(store.settings.isOn(NotificationCategory.partner), isTrue);
      expect(
        t
            .widget<Switch>(
              find.descendant(of: partner, matching: find.byType(Switch)),
            )
            .onChanged,
        isNull,
      );
      expect(service.registered.length, before);

      // 開き直しても登録しない
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: MemoryAppRepository(seededData(withPartner: true)),
            notifications: service,
            notificationSettings: store,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(service.registered.length, before);

      // オンに戻すと、登録し直す
      await openNotificationSettings(t);
      await t.tap(find.byKey(const Key('notifications.enabled')));
      await t.pumpAndSettle();
      expect(store.settings.enabled, isTrue);
      expect(service.registered.length, before + 1);
    });

    testWidgets('オフのあいだは、ホームの「通知をオンにする？」を出さない。オンに戻すと許可を聞く', (t) async {
      final service = FakeNotificationService();
      final store = MemoryNotificationSettingsStore(
        const NotificationSettings(enabled: false),
      );
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: MemoryAppRepository(seededData(withPartner: true)),
            notifications: service,
            notificationSettings: store,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(prompt), findsNothing);
      expect(service.registered, isEmpty);

      await openNotificationSettings(t);
      // オフのあいだは、許可の案内も出さない
      expect(
        find.byKey(const Key('notifications.notDetermined')),
        findsNothing,
      );
      await t.tap(find.byKey(const Key('notifications.enabled')));
      await t.pumpAndSettle();
      expect(service.requests, 1);
      expect(service.registered, hasLength(1));
    });

    testWidgets('中身を出さないにすると、サーバーには中身を出さないと写す', (t) async {
      final service = FakeNotificationService(
        current: NotificationPermission.granted,
      );
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: MemoryAppRepository(seededData(withPartner: true)),
            notifications: service,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(service.registered.last['hideContent'], isFalse);
      await openNotificationSettings(t);
      await t.scrollUntilVisible(
        find.byKey(const Key('notifications.showContent')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notifications.showContent')));
      await t.pumpAndSettle();
      expect(service.registered.last['hideContent'], isTrue);
    });

    testWidgets('アプリロックがオンなら、中身を出す設定でも、サーバーには中身を出さないと写す', (t) async {
      final service = FakeNotificationService(
        current: NotificationPermission.granted,
      );
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: MemoryAppRepository(seededData(withPartner: true)),
            notifications: service,
            lockStore: MemoryAppLockStore(true),
            authenticator: FakeAuthenticator(),
          ),
        ),
      );
      await t.pumpAndSettle();
      // ロックを解除してホームに入る
      if (find.text('ロックを解除').evaluate().isNotEmpty) {
        await t.tap(find.text('ロックを解除'));
        await t.pumpAndSettle();
      }
      expect(service.registered.last['hideContent'], isTrue);
    });

    testWidgets('断られていたら、端末の設定で変えるよう知らせる', (t) async {
      final calendar = FakeCalendarSource();
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: MemoryAppRepository(seededData(withPartner: true)),
            notifications: FakeNotificationService(
              current: NotificationPermission.denied,
            ),
            calendar: calendar,
          ),
        ),
      );
      await t.pumpAndSettle();
      await openTab(t, '設定');
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byKey(const Key('settings.notifications')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('端末の設定でオフになっています'), findsOneWidget);
      await openNotificationSettingsFromSettings(t);
      expect(find.byKey(const Key('notifications.denied')), findsOneWidget);
      await t.tap(find.text('設定を開く'));
      expect(calendar.settingsOpened, 1);
    });
  });

  group('通知を押したとき', () {
    final data = seededData(withPartner: true).copyWith(
      places: [
        Place(
          updatedAt: fixedToday,
          id: 'p1',
          name: '海辺のカフェ',
          tag: PlaceTag.food,
          addedBy: 'you',
          createdAt: fixedToday,
        ),
      ],
      plans: [
        Plan(
          createdAt: DateTime(2024),
          updatedAt: DateTime(2024),
          id: 'plan1',
          title: '水族館',
          date: DateTime(2024, 6, 8),
          createdBy: 'you',
        ),
      ],
      memories: [
        Memory(
          createdAt: DateTime(2024),
          updatedAt: DateTime(2024),
          id: 'm1',
          title: '花火大会',
          date: DateTime(2024, 4, 20),
          createdBy: 'you',
        ),
      ],
    );

    Future<FakeNotificationService> start(WidgetTester t) async {
      final service = FakeNotificationService(
        current: NotificationPermission.granted,
      );
      t.view.physicalSize = const Size(390, 844) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: MemoryAppRepository(data),
            notifications: service,
          ),
        ),
      );
      await t.pumpAndSettle();
      return service;
    }

    testWidgets('場所・思い出・予定は詳細を、まとめた予定はカレンダーのその日を開く', (t) async {
      final service = await start(t);

      service.open('place:p1');
      await t.pumpAndSettle();
      expect(find.byType(PlaceDetailScreen), findsOneWidget);

      // ほかの画面を開いていても、閉じてから開く
      service.open('memory:m1');
      await t.pumpAndSettle();
      expect(find.byType(PlaceDetailScreen), findsNothing);
      expect(find.byType(MemoryDetailScreen), findsOneWidget);

      final planId = data.plans.single.id;
      service.open('plan:$planId');
      await t.pumpAndSettle();
      expect(find.byType(MemoryDetailScreen), findsNothing);
      expect(find.byType(PlanDetailScreen), findsOneWidget);
      expect(find.text('水族館'), findsWidgets);

      service.open('calendar:2024-06-08');
      await t.pumpAndSettle();
      expect(find.byType(PlanDetailScreen), findsNothing);
      expect(find.text('2024年6月'), findsOneWidget);
      expect(
        find.byKey(const Key('calendar.entry.2024-06-08')),
        findsOneWidget,
      );
    });

    testWidgets('相手が答えた通知は答える画面を、答え合わせの通知はこれまでの質問を開く', (t) async {
      final service = await start(t);
      // まだ答えていないので、今日の質問に答える画面 (前はホームに戻るだけで、質問は下のほうにあった)
      service.open('answer');
      await t.pumpAndSettle();
      expect(find.byType(AnswerScreen), findsOneWidget);

      service.open('questions');
      await t.pumpAndSettle();
      expect(find.byType(AnswerScreen), findsNothing);
      expect(find.byType(QuestionHistoryScreen), findsOneWidget);
    });

    testWidgets('一覧は行きたいのタブを、読めない行き先はホームを開く', (t) async {
      final service = await start(t);
      int selected() =>
          t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;
      service.open('places');
      await t.pumpAndSettle();
      expect(selected(), 2);
      service.open('somethingNew:x');
      await t.pumpAndSettle();
      expect(selected(), 0);
    });
  });

  test('行き先の文字列を読む', () {
    expect(NotificationRoute.parse('home'), isA<HomeRoute>());
    expect(NotificationRoute.parse('places'), isA<PlacesRoute>());
    expect(
      NotificationRoute.parse('place:p1'),
      isA<PlaceRoute>().having((r) => r.placeId, 'placeId', 'p1'),
    );
    expect(
      NotificationRoute.parse('calendar:2024-05-04'),
      isA<CalendarRoute>().having((r) => r.day, 'day', DateTime(2024, 5, 4)),
    );
    expect(
      NotificationRoute.parse('plan:plan1'),
      isA<PlanRoute>().having((r) => r.planId, 'planId', 'plan1'),
    );
    expect(NotificationRoute.parse('answer'), isA<AnswerRoute>());
    expect(NotificationRoute.parse('questions'), isA<QuestionsRoute>());
    // 形の違うもの・知らないものはホーム
    for (final r in [
      'calendar:2024-02-30',
      'place:',
      'plan:',
      'x',
      '',
      'memory',
    ]) {
      expect(NotificationRoute.parse(r), isA<HomeRoute>(), reason: r);
    }
  });

  test('サーバーに写す設定: 中身を出さないかは、設定とアプリロックの両方で決める', () {
    const on = NotificationSettings();
    const off = NotificationSettings(showContent: false);
    Object? hide(NotificationSettings s, {required bool lock}) => s.toServer(
      lang: 'ja',
      timeZone: 'Asia/Tokyo',
      appLock: lock,
    )['hideContent'];
    expect(hide(on, lock: false), isFalse);
    expect(hide(on, lock: true), isTrue);
    expect(hide(off, lock: false), isTrue);
  });
}

Future<void> openNotificationSettingsFromSettings(WidgetTester t) async {
  await t.ensureVisible(find.byKey(const Key('settings.notifications')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('settings.notifications')));
  await t.pumpAndSettle();
}
