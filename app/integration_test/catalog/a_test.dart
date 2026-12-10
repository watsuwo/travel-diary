// 画面カタログ: A (ログイン・ペアリング) と H (ホーム)。
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:odekake_techo/ui/app_mark.dart';
import 'package:odekake_techo/data/notification_service.dart';
import 'package:odekake_techo/domain/models.dart';

import '../../test/support/fakes.dart';
import 'support.dart';

void registerA(IntegrationTestWidgetsFlutterBinding b) {
  // ── A ログイン・ペアリング ──
  catalogTest(b, 'A01', (c) async {
    await c.start(account: CatalogAccount(signedIn: false));
    await c.shot('A01');
  });
  catalogTest(b, 'A09', (c) async {
    await c.start(account: CatalogAccount(signedIn: false));
    await c.shot('A09');
  }, dark: true);
  catalogTest(b, 'A02', (c) async {
    await c.start(account: CatalogAccount());
    await c.shot('A02');
  });
  catalogTest(b, 'A03', (c) async {
    await c.start(account: CatalogAccount());
    await c.tapKey('pairing.mode.join');
    await c.shot('A03');
  });
  catalogTest(b, 'A04', (c) async {
    await c.start(account: CatalogAccount());
    await c.tapKey('pairing.birthday');
    await c.shot('A04');
  });
  catalogTest(b, 'A08', (c) async {
    await c.start(account: CatalogAccount());
    await c.tapKey('pairing.birthday');
    await c.turnWheel();
    await c.shot('A08');
  });

  Future<void> createNotebook(Cat c) async {
    await c.start(account: CatalogAccount());
    await c.tapKey('pairing.birthday');
    await c.turnWheel(DateTime(1999, 2, 3));
    await c.tapKey('date.done');
    await c.tapKey('pairing.start');
  }

  catalogTest(b, 'A05', (c) async {
    await createNotebook(c);
    await c.shot('A05');
  });
  catalogTest(b, 'A06', (c) async {
    await createNotebook(c);
    await c.tapKey('intro.start');
    await c.shot('A06');
  });
  catalogTest(b, 'A07', (c) async {
    await createNotebook(c);
    await c.tapKey('intro.start');
    await c.scrollTo(c.key('home.inviteCode'), alignment: 0.3);
    await c.shot('A07');
  });
}

void registerH(IntegrationTestWidgetsFlutterBinding b) {
  Future<void> home(Cat c, {AppData? data, bool prompt = false}) => c.start(
    data: data ?? catalogData(),
    notifications: prompt
        ? FakeNotificationService(current: NotificationPermission.notDetermined)
        : null,
  );

  catalogTest(b, 'H01', (c) async {
    await home(c);
    await c.shot('H01');
  });
  catalogTest(b, 'H02', (c) async {
    await home(c);
    await c.tapKey('question.answer');
    await c.shot('H02');
  });
  catalogTest(b, 'H03', (c) async {
    await home(c);
    await c.tapKey('question.history');
    await c.shot('H03');
  });
  catalogTest(b, 'H04', (c) async {
    await home(c, data: catalogData(plans: false));
    await c.shot('H04');
  });
  catalogTest(b, 'H05', (c) async {
    await home(c, prompt: true);
    await c.scrollTo(c.key('home.upcoming'), alignment: 0.02);
    await c.shot('H05');
  });
  catalogTest(b, 'H06', (c) async {
    await home(c, prompt: true);
    await c.scrollToEnd();
    await c.shot('H06');
  });
  catalogTest(b, 'H07', (c) async {
    await home(c, prompt: true);
    await c.scrollTo(c.key('home.todo'), alignment: 0.02);
    await c.shot('H07');
  });
  catalogTest(b, 'H08', (c) async {
    await home(c);
    await c.scrollTo(c.key('home.partnerNews'), alignment: 0.05);
    await c.shot('H08');
  });
  catalogTest(b, 'H09', (c) async {
    await home(c);
    await c.shot('H09');
  }, dark: true);
}

void main() {
  final b = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // ずっと続くキャラクターの動きは、止まるのを待つ操作 (pumpAndSettle) を終わらせないので止める
  WalkingPair.idle = false;
  registerA(b);
  registerH(b);
}
