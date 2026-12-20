// 画面を下に引っ張って更新する (docs/DESIGN.md の「引っ張って更新」)。
import 'dart:convert';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoActivityIndicator;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/plan_sync_store.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

/// はじめの [failures] 回は開けない写真の置き場所 (相手の写真を取ってこられなかったときと同じ)。
class FlakyPhotoStore extends LocalPhotoStore {
  FlakyPhotoStore(super.root, {this.failures = 1});

  int failures;
  var opened = 0;

  @override
  Future<File> open(String path) async {
    opened++;
    if (failures > 0) {
      failures--;
      throw StateError('取ってこられなかった');
    }
    return super.open(path);
  }
}

void main() {
  Future<void> pull(WidgetTester t) async {
    await t.fling(
      find.byKey(const Key('pullToRefresh')).first,
      const Offset(0, 400),
      1000,
    );
    // 更新の印が出て、処理が終わるまで
    for (var i = 0; i < 5; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await t.pump(const Duration(milliseconds: 300));
    }
    await t.pumpAndSettle();
  }

  testWidgets('ホームを引っ張ると、同期するカレンダーを読み直す。サーバーに届かなければ知らせる', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    final calendar = FakeCalendarSource(access: true);
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: repo,
          calendar: calendar,
          planSync: MemoryPlanSyncStore(
            const PlanSyncState(calendarIds: {'home'}),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final before = calendar.importRead.length;

    await pull(t);
    expect(calendar.importRead.length, greaterThan(before));
    expect(find.textContaining('通信できません'), findsNothing);

    repo.reachable = false;
    await pull(t);
    expect(find.text('インターネットにつながっていません。つながったら、自動で最新になります。'), findsOneWidget);
  });

  testWidgets('思い出を引っ張ると、開けなかった写真だけを取り直す', (t) async {
    final root = Directory.systemTemp.createTempSync('photos');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/a1.jpg').writeAsBytesSync(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
      ),
    );
    final store = FlakyPhotoStore(root, failures: 100);
    final memory = Memory(
      id: 'm1',
      title: '海辺',
      date: DateTime(2024, 4, 6),
      createdBy: 'you',
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      photos: const ['a1.jpg'],
    );
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(memories: [memory]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo, photoStore: store)));
    await t.pumpAndSettle();
    await openTab(t, 'アルバム');
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.broken_image_outlined), findsWidgets);

    // つながるようになってから引っ張ると、取り直して見える
    store.failures = 0;
    final before = store.opened;
    await pull(t);
    expect(store.opened, greaterThan(before));
    expect(find.byIcon(Icons.broken_image_outlined), findsNothing);

    // 開けた写真は、引っ張っても取り直さない
    final after = store.opened;
    await pull(t);
    expect(store.opened, after);
  });

  testWidgets('iPhone: 離せば更新される位置で軽く振動し、iOS のくるくるを少なくとも 0.8 秒出し、終わったら読み上げる', (
    t,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final haptics = <Object?>[];
    final announced = <Object?>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    t.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      (message) async {
        announced.add(((message! as Map)['data'] as Map)['message']);
        return null;
      },
    );
    try {
      final repo = MemoryAppRepository(seededData(withPartner: true));
      await t.pumpWidget(testApp(testOverrides(repo: repo)));
      await t.pumpAndSettle();
      final list = find.byKey(const Key('pullToRefresh')).first;

      // 少しだけ引いて戻すと、振動もせず、更新もしない
      final short = await t.startGesture(t.getCenter(list));
      await short.moveBy(const Offset(0, 40));
      await t.pump();
      await short.up();
      await t.pumpAndSettle();
      expect(haptics, isEmpty);

      // 離せば更新される位置まで引くと、軽く振動する (1 回だけ)
      final g = await t.startGesture(t.getCenter(list));
      for (var i = 0; i < 10; i++) {
        await g.moveBy(const Offset(0, 40));
        await t.pump();
      }
      expect(haptics, ['HapticFeedbackType.lightImpact']);
      await g.up();
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
      // サーバーにはすぐ届くが、0.8 秒たつまでは印を出しておく
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(find.byType(CupertinoActivityIndicator), findsNothing);
      expect(announced, contains('更新しました'));
      expect(haptics, ['HapticFeedbackType.lightImpact']);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('サーバーに届かなければ、知らせを出して強めに振動する', (t) async {
    final haptics = <Object?>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    final repo = MemoryAppRepository(seededData(withPartner: true))
      ..reachable = false;
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await pull(t);
    expect(find.text('インターネットにつながっていません。つながったら、自動で最新になります。'), findsOneWidget);
    expect(haptics, contains('HapticFeedbackType.heavyImpact'));
  });
}
