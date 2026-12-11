// 画面カタログ: C (カレンダー)。
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:odekake_techo/ui/app_mark.dart';

import 'support.dart';

void registerC(IntegrationTestWidgetsFlutterBinding b) {
  /// カレンダーのタブを開いて、12 月にする。
  Future<void> december(Cat c) async {
    await c.start(data: catalogData());
    await c.tapTab('カレンダー');
    await c.tapTooltip('次の月');
  }

  Future<void> openPlan(Cat c) async {
    await december(c);
    await c.tapKey('calendar.plan.p1');
  }

  Future<void> editPlan(Cat c) async {
    await openPlan(c);
    await c.tapKey('planDetail.more');
    await c.tapKey('planDetail.edit');
  }

  catalogTest(b, 'C01', (c) async {
    await december(c);
    await c.shot('C01');
  });
  catalogTest(b, 'C12', (c) async {
    await december(c);
    await c.shot('C12');
  }, dark: true);
  // 今月 (11 月) の一覧: 行った予定と思い出を振り返る
  catalogTest(b, 'C13', (c) async {
    await c.start(data: catalogData());
    await c.tapTab('カレンダー');
    await c.scrollTo(c.key('calendar.legend'), alignment: 0.1);
    await c.shot('C13');
  });
  catalogTest(b, 'C02', (c) async {
    await december(c);
    await c.tapKey('diary.month.choose');
    await c.shot('C02');
  });
  catalogTest(b, 'C03', (c) async {
    await december(c);
    await c.scrollTo(c.key('calendar.legend'), alignment: 0.1);
    await c.shot('C03');
  });
  catalogTest(b, 'C04', (c) async {
    await editPlan(c);
    await c.shot('C04');
  });
  catalogTest(b, 'C05', (c) async {
    await editPlan(c);
    await c.tapKey('plan.date');
    await c.shot('C05');
  });
  catalogTest(b, 'C11', (c) async {
    await editPlan(c);
    await c.tapKey('plan.date');
    await c.tapKeyLast('diary.month.choose');
    await c.shot('C11');
  });
  catalogTest(b, 'C06', (c) async {
    await editPlan(c);
    await c.tapKey('plan.time');
    await c.shot('C06');
  });
  catalogTest(b, 'C07', (c) async {
    await editPlan(c);
    await c.tapKey('plan.place');
    await c.shot('C07');
  });
  catalogTest(b, 'C08', (c) async {
    await editPlan(c);
    await c.shot('C08');
  });
  catalogTest(b, 'C09', (c) async {
    await openPlan(c);
    await c.tapKey('planDetail.more');
    await c.tapKey('planDetail.delete');
    await c.shot('C09');
  });
  catalogTest(b, 'C14', (c) async {
    await openPlan(c);
    await c.shot('C14', wait: 2);
  });
  catalogTest(b, 'C10', (c) async {
    await december(c);
    await c.tapKey('calendar.add');
    await c.shot('C10');
  });
}

void main() {
  final b = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // ずっと続くキャラクターの動きは、止まるのを待つ操作 (pumpAndSettle) を終わらせないので止める
  WalkingPair.idle = false;
  registerC(b);
}
