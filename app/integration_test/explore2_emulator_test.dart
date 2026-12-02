// 探索のテスト 2 (一時的なもの。コミットしない)。人がふつうに使う流れを、画面に見えている文字・アイコンを押して進める。
// 相手 (けんた) は別の端末の代わりに、裏で本物の SDK から動かす。1 つの操作が失敗しても記録して次へ進む。
//
//   cd firebase && npm run emulators を起動しておき、
//   cd app && SHOT_DIR=... flutter drive -d <ID> --driver=test_driver/integration_test.dart \
//     --target=integration_test/explore2_emulator_test.dart \
//     --dart-define=USE_FIREBASE=true --dart-define=USE_FIREBASE_EMULATOR=true
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/domain/ids.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/questions.dart';
import 'package:odekake_techo/state/app_controller.dart'
    show photoStoreProvider;

import '../test/support/fakes.dart' show testOverrides, testApp;
import 'firebase_emulator_test.dart' show Device, clearEmulators;

const notesPath =
    '/private/tmp/claude-501/-Users-wataru-dev-travel-diary/42f77393-5a69-4404-acf1-0ed99d7b588d/scratchpad/notes2.txt';

void note(String s) {
  File(notesPath).writeAsStringSync('$s\n', mode: FileMode.append);
  // ignore: avoid_print
  print('[探索2] $s');
}

final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg==',
);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var shots = 0;

  testWidgets('ふたりの 1 か月を、画面の文字を押して過ごす', (t) async {
    Future<void> shot(String name) async {
      try {
        await binding.takeScreenshot(
          'x2_${(shots++).toString().padLeft(2, '0')}_$name',
        );
      } catch (e) {
        note('撮影に失敗 $name: $e');
      }
    }

    Future<void> wait([int ms = 700]) async {
      for (var i = 0; i < ms ~/ 100; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    /// 人が目で探すように、見えるまでスクロールしてから押す。
    Future<void> tapText(
      String text, {
      bool last = false,
      bool contains = false,
    }) async {
      final f = contains ? find.textContaining(text) : find.text(text);
      for (var i = 0; i < 20 && f.hitTestable().evaluate().isEmpty; i++) {
        final size = t.view.physicalSize / t.view.devicePixelRatio;
        await t.dragFrom(
          Offset(size.width / 2, size.height * 0.6),
          const Offset(0, -250),
        );
        await wait(300);
      }
      final hit = f.hitTestable();
      await t.tap(last ? hit.last : hit.first);
      await wait();
    }

    Future<void> tapIcon(String tooltip) async {
      await t.tap(find.byTooltip(tooltip).hitTestable().last);
      await wait();
    }

    Future<void> tab(String label) async {
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await wait(900);
    }

    Future<void> typeInto(String label, String text) async {
      final field = find.widgetWithText(TextField, label);
      await t.enterText(field.hitTestable().last, text);
      await wait(300);
    }

    Future<void> back() async {
      final b = find.byType(BackButton).hitTestable();
      if (b.evaluate().isNotEmpty) {
        await t.tap(b.last);
      } else {
        await t.pageBack();
      }
      await wait(900);
    }

    var failed = 0;

    /// 1 つの使い方。失敗したら記録し、画面を撮って先へ進む (戻れるところまで戻る)。
    Future<void> step(String name, Future<void> Function() body) async {
      final sw = Stopwatch()..start();
      try {
        await body();
        final e = t.takeException();
        if (e != null) note('例外 ($name): $e');
        note('○ $name (${sw.elapsedMilliseconds}ms)');
      } catch (e) {
        failed++;
        note('× $name: ${'$e'.split('\n').first}');
        await shot('fail_$name');
        t.takeException();
        // ダイアログ・シート (右上の ×)・詳細の画面を閉じる
        for (var i = 0; i < 4; i++) {
          final cancel = find.text('やめる').hitTestable();
          final close = find.byTooltip('閉じる').hitTestable();
          final keep = find.byKey(const Key('discard.confirm')).hitTestable();
          if (keep.evaluate().isNotEmpty) {
            await t.tap(keep.last);
          } else if (cancel.evaluate().isNotEmpty) {
            await t.tap(cancel.last);
          } else if (close.evaluate().isNotEmpty) {
            await t.tap(close.last);
          } else if (find
              .byType(BackButton)
              .hitTestable()
              .evaluate()
              .isNotEmpty) {
            await t.tap(find.byType(BackButton).hitTestable().last);
          } else {
            break;
          }
          await wait(600);
        }
      }
    }

    await clearEmulators();
    File(notesPath).writeAsStringSync('');
    final me = await Device.open('saki');
    final tmp = Directory.systemTemp.createTempSync('explore2');
    final photoRoot = Directory('${tmp.path}/docs')..createSync();
    final picks = [
      for (var i = 0; i < 3; i++)
        (File('${tmp.path}/p$i.png')..writeAsBytesSync(png)).path,
    ];
    final picked = <String>[];
    final overrides = testOverrides(
      repo: me.repo,
      clock: DateTime.now,
      photoRoot: photoRoot,
      pickedPhotos: picked,
    );
    overrides[1] = photoStoreProvider.overrideWithValue(
      FirebasePhotoStore(photoRoot, me.storage),
    );
    await t.pumpWidget(testApp(overrides));
    await wait(1500);
    late final Device kenta;

    // ---- はじめての日
    await step('手帳を作る (呼び名と誕生日を入れる)', () async {
      await t.enterText(find.byType(TextField).first, 'さき');
      await wait(300);
      await tapText('誕生日', contains: true);
      // 人はホイールを回して選ぶ
      await t.drag(
        find.byType(ListWheelScrollView).at(2),
        const Offset(0, -200),
      );
      await wait(800);
      await shot('birthday_wheel');
      await tapText('この日にする');
      await tapText('はじめる');
      await wait(2500);
      await shot('intro');
      await tapText('はじめる', last: true).catchError((_) {});
      await wait(1500);
      await shot('home_alone');
    });

    await step('相手が招待コードで参加する', () async {
      kenta = await Device.open('kenta');
      await kenta.repo.joinPair(code: me.now.pair!.inviteCode, myName: 'けんた');
      await me.until((d) => d.pair?.isComplete ?? false);
      await wait(1500);
      await shot('home_paired');
    });

    await step('ホームの案内を「あとで」で閉じる', () async {
      for (var i = 0; i < 3; i++) {
        final later = find.text('あとで').hitTestable();
        if (later.evaluate().isEmpty) break;
        await t.tap(later.first);
        await wait();
      }
      await shot('home_after_later');
    });

    // ---- 行きたい場所を貯める
    Future<void> savePlace(String name, String tag) async {
      await tab('行きたい');
      await t.tap(find.widgetWithText(FloatingActionButton, '保存'));
      await wait();
      await typeInto('名前(お店・場所)', name);
      await tapText(tag, last: true);
      await t.tap(find.widgetWithText(FilledButton, '保存').hitTestable().last);
      await wait(1000);
    }

    await step('行きたい場所を 5 つ保存する', () async {
      for (final (n, tag) in [
        ('鎌倉の大仏', '観光'),
        ('海辺のカフェ', 'ご飯'),
        ('葉山の海', '自然'),
        ('雑貨屋 ぽると', 'お店'),
        ('箱根 温泉', '旅行'),
      ]) {
        await savePlace(n, tag);
      }
      await me.until((d) => d.places.length == 5);
      await shot('places5');
    });

    await step('とても長い名前 (150 文字) の場所を保存する', () async {
      final long = 'とても長い名前のお店' * 15;
      await savePlace(long, 'ご飯');
      await wait(2000);
      final saved = me.now.places.any((p) => p.name == long);
      note(
        '  長い名前: 画面で保存=${find.textContaining('とても長い名前').evaluate().isNotEmpty} / '
        'サーバーに届いた=${kenta.now.places.any((p) => p.name == long)} / 自分のデータ=$saved / 拒まれた書き込み=${me.writeErrors.length}',
      );
      await shot('long_name');
    });

    await step('保存ボタンを素早く 2 回押す', () async {
      await tab('行きたい');
      await t.tap(find.widgetWithText(FloatingActionButton, '保存'));
      await wait();
      await typeInto('名前(お店・場所)', '連打のお店');
      await tapText('ご飯', last: true);
      final btn = find.widgetWithText(FilledButton, '保存');
      await t.tap(btn.hitTestable().last);
      await t.pump(const Duration(milliseconds: 50));
      final second = btn.hitTestable();
      final enabled =
          second.evaluate().isNotEmpty &&
          t.widget<FilledButton>(second.last).onPressed != null;
      note('  連打: 1 回目のあとも保存を押せる=$enabled');
      if (enabled) await t.tap(second.last);
      await wait(1500);
      final n = me.now.places.where((p) => p.name == '連打のお店').length;
      note('  連打: 保存された数=$n');
    });

    await step('場所の名前とタグを直す (相手にも届く)', () async {
      await tab('行きたい');
      await tapText('雑貨屋 ぽると');
      await tapIcon('編集');
      await typeInto('名前(お店・場所)', '雑貨屋 ぽると 本店');
      await tapText('その他', last: true);
      await t.tap(find.widgetWithText(FilledButton, '保存').hitTestable().last);
      await wait(1200);
      await kenta.until((d) => d.places.any((p) => p.name == '雑貨屋 ぽると 本店'));
      await shot('place_edited');
      await back();
    });

    await step('自分が直している途中で、相手が同じ場所の名前を変える', () async {
      await tab('行きたい');
      await tapText('葉山の海');
      await tapIcon('編集');
      final target = me.now.places.firstWhere((p) => p.name == '葉山の海');
      await kenta.repo.updatePlace(target.copyWith(name: '葉山の海 (けんたが直した)'));
      await wait(1500);
      await shot('editing_while_partner_changed');
      final field = find.widgetWithText(TextField, '名前(お店・場所)');
      note('  編集中の欄の文字: ${t.widget<TextField>(field.last).controller?.text}');
      await typeInto('名前(お店・場所)', '葉山の海 (さきが直した)');
      await t.tap(find.widgetWithText(FilledButton, '保存').hitTestable().last);
      await wait(1500);
      final now = kenta.now.places.firstWhere((p) => p.id == target.id).name;
      note('  最後に残った名前: $now (相手の変更は知らせなく上書きされたか)');
      await back();
    });

    // ---- 予定を立てる
    await step('カレンダーで、時刻つき・2 か所の予定を追加する', () async {
      await tab('カレンダー');
      await t.tap(find.widgetWithText(FloatingActionButton, '追加'));
      await wait();
      await typeInto('予定の名前', '鎌倉デート');
      await tapText('時刻を選ぶ');
      await t.drag(
        find.byType(ListWheelScrollView).first,
        const Offset(0, -120),
      );
      await wait(600);
      await tapText('この時刻にする');
      await tapText('場所を追加');
      await tapText('鎌倉の大仏');
      await tapText('海辺のカフェ');
      await shot('place_pick');
      await t.tap(find.byKey(const Key('place.pick.done')));
      await wait();
      await shot('plan_sheet');
      await t.tap(find.widgetWithText(FilledButton, '追加').hitTestable().last);
      await wait(1500);
      final p = me.now.plans.firstWhere((p) => p.title == '鎌倉デート');
      note('  予定: ${ymd(p.date)} ${p.startTime} 場所${p.placeIds.length}か所');
      await shot('calendar_with_plan');
    });

    await step('予定を開いて時刻を外し、日付を変える', () async {
      await tab('ホーム');
      await tapText('鎌倉デート');
      await shot('plan_detail');
      await tapIcon('予定を編集');
      await tapText('時刻を外す').catchError((_) async {
        await t.tap(find.byTooltip('時刻を外す').last);
        await wait();
      });
      await tapText('日付');
      await shot('date_picker');
      final tomorrow = DateTime.now().add(const Duration(days: 2));
      await t.tap(find.text('${tomorrow.day}').hitTestable().last);
      await wait(400);
      await tapText('OK').catchError((_) => tapText('決定'));
      await t.tap(find.widgetWithText(FilledButton, '保存').hitTestable().last);
      await wait(1500);
      final p = me.now.plans.firstWhere((p) => p.title == '鎌倉デート');
      note('  直した予定: ${ymd(p.date)} 時刻=${p.startTime}');
      await shot('plan_edited');
      await back();
    });

    // ---- 行ったあと
    await step('相手が入れた昨日の予定を、ホームから思い出にする (写真 2 枚)', () async {
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final cafe = me.now.places.firstWhere((p) => p.name == '海辺のカフェ');
      await kenta.repo.addPlan(
        Plan(
          id: newId(),
          title: '海辺ランチ',
          date: DateTime(yesterday.year, yesterday.month, yesterday.day),
          createdBy: kenta.uid,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          placeIds: [cafe.id],
        ),
      );
      await me.until((d) => d.plans.any((p) => p.title == '海辺ランチ'));
      await tab('ホーム');
      await wait(1200);
      await shot('home_make_memory');
      await tapText('思い出にする', contains: true);
      picked
        ..clear()
        ..addAll(picks.take(2));
      await tapText('写真を選ぶ').catchError((_) => tapText('追加'));
      await shot('make_memory');
      await tapText('思い出に残す');
      await wait(3500);
      await kenta.until((d) => d.memories.any((m) => m.title == '海辺ランチ'));
      final m = me.now.memories.firstWhere((m) => m.title == '海辺ランチ');
      note(
        '  思い出: 写真${m.photos.length}枚 場所${m.placeIds.length} 予定から=${m.planId != null}',
      );
      await shot('home_after_memory');
    });

    await step('思い出を直す (写真を 1 枚外し、1 枚足し、題名を変える)', () async {
      await tab('思い出');
      await tapText('海辺ランチ');
      await tapIcon('編集');
      await t.tap(find.byTooltip('外す').hitTestable().first);
      await wait();
      picked
        ..clear()
        ..add(picks[2]);
      await tapText('写真を選ぶ', contains: true).catchError((_) => tapText('追加'));
      await typeInto('タイトル', '海辺ランチ 最高だった');
      await shot('memory_edit');
      await t.tap(find.widgetWithText(FilledButton, '保存').hitTestable().last);
      await wait(3000);
      final m = me.now.memories.firstWhere((m) => m.title.startsWith('海辺ランチ'));
      note('  直した思い出: ${m.title} 写真${m.photos.length}枚 (期待 2)');
      await shot('memory_detail_edited');
      await back();
    });

    await step('思い出を作ってすぐ消す (写真つき)', () async {
      await tab('思い出');
      await t.tap(find.widgetWithText(FloatingActionButton, '追加'));
      await wait();
      await typeInto('タイトル', 'すぐ消す思い出');
      picked
        ..clear()
        ..add(picks[0]);
      await tapText('写真を選ぶ', contains: true);
      await tapText('思い出に残す');
      await wait(3000);
      await tapText('すぐ消す思い出');
      await tapIcon('削除');
      await t.tap(find.widgetWithText(FilledButton, '削除').last);
      await wait(1500);
      await kenta.until((d) => !d.memories.any((m) => m.title == 'すぐ消す思い出'));
    });

    // ---- 記念日と呼び名
    await step('設定で記念日を追加する', () async {
      await tab('設定');
      await tapText('記念日を追加');
      await typeInto('名前', '初めて会った日');
      await tapText('未選択');
      await t.drag(
        find.byType(ListWheelScrollView).at(1),
        const Offset(0, 160),
      );
      await wait(800);
      await tapText('この日にする');
      await shot('anniversary');
      await t.tap(find.widgetWithText(FilledButton, '保存').hitTestable().last);
      await wait(1500);
      await kenta.until((d) => d.specialDays.any((s) => s.title == '初めて会った日'));
    });

    await step('呼び名を変える', () async {
      await tab('設定');
      await tapText('あなたの呼び名');
      await t.enterText(find.byType(TextField).hitTestable().last, 'さきちゃん');
      await wait(300);
      await t.tap(find.widgetWithText(FilledButton, '保存').hitTestable().last);
      await wait(1500);
      await kenta.until((d) => d.pair!.names[me.uid] == 'さきちゃん');
      await shot('settings_renamed');
    });

    // ---- 今日の質問
    await step('今日の質問に答え、相手も答えると答え合わせができる', () async {
      await tab('ホーム');
      await tapText('答える');
      await t.enterText(find.byType(TextField).hitTestable().last, '小学生のときの鎌倉');
      await wait(300);
      await shot('question');
      await t
          .tap(find.widgetWithText(FilledButton, '答える').hitTestable().last)
          .catchError((_) async {
            await t.tap(find.byKey(const Key('question.submit')));
          });
      await wait(1500);
      final q = todayQuestion(me.now, DateTime.now())?.question;
      if (q != null) {
        await kenta.repo.answerQuestion(
          Answer(
            questionId: q.id,
            uid: kenta.uid,
            text: '沖縄の水族館',
            answeredAt: DateTime.now(),
          ),
        );
      } else {
        note('  今日の質問が見つからない (相手の答えを入れられない)');
      }
      await wait(3000);
      await shot('question_revealed');
      note(
        '  相手の答えが画面に出た=${find.textContaining('沖縄の水族館').evaluate().isNotEmpty}',
      );
      await back().catchError((_) {});
    });

    // ---- 圏外
    await step('圏外で場所を保存し、つながったら相手に届く', () async {
      await me.db.disableNetwork();
      await savePlace('圏外で見つけたパン屋', 'お店');
      await wait(1500);
      final local = find.text('圏外で見つけたパン屋').evaluate().isNotEmpty;
      final partnerBefore = kenta.now.places.any((p) => p.name == '圏外で見つけたパン屋');
      await shot('offline_saved');
      await me.db.enableNetwork();
      final sw = Stopwatch()..start();
      await kenta.until((d) => d.places.any((p) => p.name == '圏外で見つけたパン屋'));
      note(
        '  圏外: 自分の画面に出た=$local 相手に先に届いた=$partnerBefore つながってから届くまで${sw.elapsedMilliseconds}ms',
      );
    });

    await step('圏外で写真つきの思い出を残す', () async {
      await me.db.disableNetwork();
      await tab('思い出');
      await t.tap(find.widgetWithText(FloatingActionButton, '追加'));
      await wait();
      await typeInto('タイトル', '圏外の思い出');
      picked
        ..clear()
        ..add(picks[1]);
      await tapText('写真を選ぶ', contains: true);
      final sw = Stopwatch()..start();
      await tapText('思い出に残す');
      // Storage はエミュレーターにつながったまま。Firestore だけ圏外
      for (
        var i = 0;
        i < 60 && find.text('思い出に残す').evaluate().isNotEmpty;
        i++
      ) {
        await wait(500);
      }
      note(
        '  圏外の思い出: 画面が閉じるまで${sw.elapsedMilliseconds}ms 閉じた=${find.text('思い出に残す').evaluate().isEmpty}',
      );
      await shot('offline_memory');
      await me.db.enableNetwork();
      await kenta.until((d) => d.memories.any((m) => m.title == '圏外の思い出'));
    });

    // ---- 探す (前回と同じものを短く)
    await step('行きたいで「カフェ」を探し、タグで絞り、条件を外す', () async {
      await tab('行きたい');
      await t.enterText(find.byType(TextField).first, 'カフェ');
      await wait();
      await shot('search_cafe');
      await tapText('タグ');
      await tapText('ご飯', last: true);
      await tapText('件を見る', contains: true);
      await tapText('条件を外す');
      await shot('search_cleared');
    });

    // ---- 解除
    await step('ペアを解除する', () async {
      await tab('設定');
      await tapText('ペアの解除');
      await shot('unpair');
      await tapText('ペアを解除');
      await t.tap(find.widgetWithText(FilledButton, '解除').hitTestable().last);
      await wait(2500);
      await shot('unpaired');
      await kenta.until((d) => d.pair?.isUnpaired ?? false);
      note(
        '  解除: 画面に「ペアを解除しました」=${find.text('ペアを解除しました').evaluate().isNotEmpty}',
      );
    });

    note('拒まれた書き込み: 自分=${me.writeErrors} 相手=${kenta.writeErrors}');
    note('読み込みのエラー: 自分=${me.streamErrors}');
    note('失敗した使い方: $failed');
    await shot('end');
    await kenta.close();
    await me.close();
  }, timeout: const Timeout(Duration(minutes: 20)));
}
