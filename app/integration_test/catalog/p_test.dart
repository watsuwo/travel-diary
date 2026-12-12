// 画面カタログ: P (行きたい)。
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:odekake_techo/ui/app_mark.dart';

import 'support.dart';

void registerP(IntegrationTestWidgetsFlutterBinding b) {
  Future<void> places(Cat c, {bool untagged = false}) async {
    await c.start(data: catalogData(untaggedCafe: untagged));
    await c.tapTab('行きたい');
  }

  Future<void> search(Cat c, String q) => c.enter('list.search', q);

  Future<void> openFilter(Cat c) => c.tapKey('places.filters');

  /// 絞り込みシートで、神奈川県を開く。
  Future<void> expandKanagawa(Cat c) async {
    await c.tapText('神奈川県');
  }

  /// 神奈川県の全域を選ぶ (開いたあと、中の「神奈川県」の行を押す)。
  Future<void> pickKanagawa(Cat c) async {
    await expandKanagawa(c);
    await c.tap(find.text('神奈川県').last);
  }

  // ── 一覧・タブ・検索・並べ替え ──
  catalogTest(b, 'P01', (c) async {
    await places(c);
    await c.shot('P01');
  });
  catalogTest(b, 'P02', (c) async {
    await places(c);
    await c.tapKey('places.filter.visited');
    await c.shot('P02');
  });
  catalogTest(b, 'P34', (c) async {
    await places(c);
    await c.tapKey('places.filter.all');
    await c.shot('P34');
  });
  catalogTest(b, 'P08', (c) async {
    await places(c);
    await search(c, '水族館');
    await c.shot('P08');
  });
  catalogTest(b, 'P09', (c) async {
    await places(c);
    await search(c, '存在しない場所');
    await c.shot('P09');
  });
  catalogTest(b, 'P10', (c) async {
    await places(c);
    await c.tapKey('places.sort');
    await c.shot('P10');
  });
  catalogTest(b, 'P33', (c) async {
    await places(c);
    await c.tapKey('places.sort');
    await c.tapKey('sheet.option.1');
    await c.shot('P33');
  });
  catalogTest(b, 'P35', (c) async {
    await places(c);
    await search(c, '神奈川');
    await c.tapKey('places.filter.visited');
    await c.shot('P35');
  });
  catalogTest(b, 'P11', (c) async {
    await places(c);
    await c.tapKey('places.viewToggle');
    await c.shot('P11', wait: 4);
  });
  catalogTest(b, 'P19', (c) async {
    await places(c);
    await search(c, 'パン屋');
    await c.tapKey('places.viewToggle');
    await c.shot('P19');
  });
  catalogTest(b, 'P26', (c) async {
    await c.start(
      data: catalogData().copyWith(places: [], plans: []),
    );
    await c.tapTab('行きたい');
    await c.shot('P26');
  });
  catalogTest(b, 'P41', (c) async {
    await places(c);
    await c.shot('P41');
  }, dark: true);

  // ── 絞り込み ──
  catalogTest(b, 'P03', (c) async {
    await places(c);
    await openFilter(c);
    await c.shot('P03');
  });
  catalogTest(b, 'P04', (c) async {
    await places(c);
    await openFilter(c);
    await pickKanagawa(c);
    await c.shot('P04');
  });
  catalogTest(b, 'P05', (c) async {
    await places(c);
    await openFilter(c);
    await pickKanagawa(c);
    await c.tapKey('sheet.apply');
    await c.shot('P05');
  });
  catalogTest(b, 'P06', (c) async {
    await places(c);
    await openFilter(c);
    await c.tapKey('sheet.tag.none');
    await c.shot('P06');
  });
  catalogTest(b, 'P07', (c) async {
    await places(c);
    await openFilter(c);
    await pickKanagawa(c);
    await c.tapKey('sheet.apply');
    await openFilter(c);
    await c.tapKey('sheet.clear');
    await c.tapKey('sheet.apply');
    await c.shot('P07');
  });
  catalogTest(b, 'P27', (c) async {
    await places(c);
    await search(c, '神奈川');
    await openFilter(c);
    await c.tap(find.text('ご飯').last);
    await c.tap(find.text('けんた').last);
    await c.shot('P27');
  });
  catalogTest(b, 'P28', (c) async {
    await places(c);
    await search(c, '神奈川');
    await openFilter(c);
    await c.tap(find.text('ご飯').last);
    await c.tap(find.text('けんた').last);
    await c.tapKey('sheet.apply');
    await c.shot('P28');
  });
  catalogTest(b, 'P29', (c) async {
    await places(c);
    await search(c, '神奈川');
    await openFilter(c);
    await c.tap(find.text('ご飯').last);
    await c.tap(find.text('けんた').last);
    await c.tapKey('sheet.apply');
    await c.tapKey('places.viewToggle');
    await c.shot('P29', wait: 4);
  });
  catalogTest(b, 'P30', (c) async {
    await places(c);
    await search(c, '神奈川');
    await openFilter(c);
    await c.tap(find.text('ご飯').last);
    await c.tap(find.text('けんた').last);
    await c.tapKey('sheet.apply');
    await openFilter(c);
    await c.tapKey('sheet.clear');
    await c.tapKey('sheet.apply');
    await c.shot('P30');
  });
  catalogTest(b, 'P31', (c) async {
    await places(c);
    await openFilter(c);
    await expandKanagawa(c);
    await c.tap(find.text('藤沢市').last);
    await c.shot('P31');
  });
  catalogTest(b, 'P32', (c) async {
    await places(c);
    await openFilter(c);
    await expandKanagawa(c);
    await c.tap(find.text('藤沢市').last);
    await c.tapKey('sheet.apply');
    await c.shot('P32');
  });
  catalogTest(b, 'P38', (c) async {
    await places(c, untagged: true);
    await openFilter(c);
    await c.tapKey('sheet.tag.none');
    await c.shot('P38');
  });
  catalogTest(b, 'P39', (c) async {
    await places(c, untagged: true);
    await openFilter(c);
    await c.tapKey('sheet.tag.none');
    await c.tapKey('sheet.apply');
    await c.shot('P39');
  });
  catalogTest(b, 'P42', (c) async {
    await places(c);
    await openFilter(c);
    await c.tap(find.text('ご飯').last);
    await expandKanagawa(c);
    await c.tap(find.text('けんた').last);
    await c.shot('P42');
  }, dark: true);

  // ── 場所の詳細・編集・削除・予定 ──
  Future<void> detail(Cat c, String name, {bool untagged = false}) async {
    await places(c, untagged: untagged);
    await c.tapKey('places.filter.all');
    await c.tap(find.text(name));
    await c.settle(seconds: 3);
  }

  catalogTest(b, 'P12', (c) async {
    await detail(c, '海辺のカフェ');
    await c.shot('P12', wait: 2);
  });
  catalogTest(b, 'P40', (c) async {
    await detail(c, '海辺のカフェ', untagged: true);
    await c.shot('P40', wait: 2);
  });
  catalogTest(b, 'P13', (c) async {
    await detail(c, '海辺のカフェ');
    await c.tapKey('place.more');
    await c.tapKey('place.edit');
    await c.shot('P13');
  });
  catalogTest(b, 'P14', (c) async {
    await detail(c, '海辺のカフェ');
    await c.tapKey('place.more');
    await c.tapKey('place.delete');
    await c.shot('P14');
  });
  catalogTest(b, 'P15', (c) async {
    await detail(c, '海辺のカフェ');
    await c.tapKey('place.pickLocation');
    await c.shot('P15', wait: 4);
  });
  catalogTest(b, 'P16', (c) async {
    await detail(c, '海辺のカフェ');
    await c.tapKey('place.schedule');
    await c.shot('P16');
  });
  catalogTest(b, 'P17', (c) async {
    await detail(c, '海辺のカフェ');
    await c.tapKey('place.schedule');
    await c.tapKey('datePick.other');
    await c.shot('P17');
  });
  catalogTest(b, 'P20', (c) async {
    await detail(c, '商店街のパン屋');
    await c.shot('P20');
  });
  catalogTest(b, 'P21', (c) async {
    await detail(c, '江の島の水族館');
    await c.shot('P21', wait: 2);
  });
  catalogTest(b, 'P22', (c) async {
    await detail(c, '江の島の水族館');
    await c.scrollToEnd();
    await c.shot('P22', wait: 2);
  });
  catalogTest(b, 'P23', (c) async {
    await detail(c, '箱根の温泉宿');
    await c.shot('P23', wait: 2);
  });

  // ── 保存シート ──
  catalogTest(b, 'P18', (c) async {
    await places(c);
    await c.tapKey('places.add');
    await c.shot('P18');
  });
  catalogTest(b, 'P24', (c) async {
    await places(c);
    await c.tapKey('places.add');
    await c.enter('save.name', '海辺のカフェ');
    await c.tapKey('save.submit');
    await c.shot('P24');
  });
  catalogTest(b, 'P25', (c) async {
    await places(c);
    await c.tapKey('places.add');
    await c.enter('save.name', '代々木公園');
    await c.tapKey('save.close');
    await c.shot('P25');
  });
  catalogTest(b, 'P36', (c) async {
    await places(c);
    await c.tapKey('places.add');
    await c.enter('save.name', '代々木公園');
    await c.tapKey('save.tag.food');
    await c.shot('P36');
  });
  catalogTest(b, 'P37', (c) async {
    await places(c);
    await c.tapKey('places.add');
    await c.enter('save.name', '代々木公園');
    await c.tapKey('save.tag.food');
    await c.tapKey('save.tag.food');
    await c.shot('P37');
  });
}

void main() {
  final b = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // ずっと続くキャラクターの動きは、止まるのを待つ操作 (pumpAndSettle) を終わらせないので止める
  WalkingPair.idle = false;
  registerP(b);
}
