// 結合テスト: アプリの Firebase の部分を、Firebase Local Emulator Suite (Auth・Firestore・Storage・Functions) に
// 本物の SDK でつないで確かめる。セキュリティルール・Cloud Functions の joinPair・サーバーの時刻・
// 書き込みがサーバーに届くまでの動き (hasPendingWrites) は、偽物の Firestore では確かめられないので、ここで見る。
//
// ユニットテスト (test/data/firestore_app_repository_test.dart) とは分ける。そちらは偽物の Firestore で、
// アプリが読み書きする形と、Firebase なしで決まること (エラーの置き換えなど) を、端末なしで速く確かめる。
//
// 端末 (シミュレーター・エミュレーター) の上で動かす。エミュレーターは firebase/ の npm スクリプトが起動する:
//
//   cd firebase && DEVICE=<デバイス ID> npm run test:app
//
// 端末 2 台の代わりに、名前の違う Firebase アプリを 2 つ (さき・けんた) 立て、それぞれ匿名でログインする
// (アプリは Apple・Google でログインするが、エミュレーターでは匿名のログインで代わりにする)。
// 書き込みがルールで拒まれたら writeErrors に入るので、各テストの終わりに空であることを確かめる。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:odekake_techo/data/app_repository.dart';
import 'package:odekake_techo/data/firebase_setup.dart';
import 'package:odekake_techo/data/firebase_weekend_service.dart';
import 'package:odekake_techo/data/firestore_app_repository.dart';
import 'package:odekake_techo/data/photo_key_store.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/domain/ids.dart';
import 'package:odekake_techo/domain/photo_key.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/weekend.dart';
import 'package:odekake_techo/state/app_controller.dart';

import '../test/support/fakes.dart' show testOverrides;

/// エミュレーターの中のデータを消す (テストごとに、まっさらから始める)。
Future<void> clearEmulators() async {
  final client = HttpClient();
  try {
    for (final url in [
      'http://$emulatorHost:${EmulatorPorts.firestore}/emulator/v1/projects/$emulatorProjectId/databases/(default)/documents',
      'http://$emulatorHost:${EmulatorPorts.auth}/emulator/v1/projects/$emulatorProjectId/accounts',
    ]) {
      // 前のテストのつながりが切れきる前だと、499 が返ることがあるので、何回か試す
      for (var attempt = 1; ; attempt++) {
        final res = await (await client.deleteUrl(Uri.parse(url))).close();
        await res.drain<void>();
        if (res.statusCode == 200) break;
        if (attempt == 5) {
          throw StateError('エミュレーターのデータを消せなかった ($url: ${res.statusCode})');
        }
        await Future<void>.delayed(Duration(milliseconds: 200 * attempt));
      }
    }
  } on SocketException catch (e) {
    throw StateError(
      'エミュレーターにつながらない。cd firebase && npm run test:app で動かす ($e)',
    );
  } finally {
    client.close();
  }
}

/// Firestore のエミュレーターの文書を、ルールを通さずに (管理者として) 読む。なければ null。
/// Cloud Functions だけが書く文書 (通知のまとめの状態など) を確かめるのに使う。
Future<Map<String, Object?>?> adminGet(String path) async {
  final client = HttpClient();
  try {
    final req = await client.getUrl(
      Uri.parse(
        'http://$emulatorHost:${EmulatorPorts.firestore}/v1/projects/$emulatorProjectId/databases/(default)/documents/$path',
      ),
    );
    req.headers.set('Authorization', 'Bearer owner');
    final res = await req.close();
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode == 404) return null;
    return (jsonDecode(body) as Map<String, Object?>)['fields']
        as Map<String, Object?>?;
  } finally {
    client.close();
  }
}

/// Firestore のエミュレーターに、ルールを通さずに (管理者として) 文書を書く。
/// サーバーだけが書く文書 (週末の案の材料の駅・店・イベント) を置くのに使う。
Future<void> adminSet(String path, Map<String, Object?> data) async {
  Object? encode(Object? v) => switch (v) {
    null => {'nullValue': null},
    final bool b => {'booleanValue': b},
    final int i => {'integerValue': '$i'},
    final double d => {'doubleValue': d},
    final String s => {'stringValue': s},
    final List<Object?> l => {
      'arrayValue': {'values': l.map(encode).toList()},
    },
    _ => throw ArgumentError(v),
  };
  final client = HttpClient();
  try {
    final req = await client.patchUrl(
      Uri.parse(
        'http://$emulatorHost:${EmulatorPorts.firestore}/v1/projects/$emulatorProjectId/databases/(default)/documents/$path',
      ),
    );
    req.headers
      ..set('Authorization', 'Bearer owner')
      ..contentType = ContentType.json;
    req.write(
      jsonEncode({
        'fields': {for (final e in data.entries) e.key: encode(e.value)},
      }),
    );
    final res = await req.close();
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode != 200) throw StateError('$path: $body');
  } finally {
    client.close();
  }
}

/// その人の時間帯での、いまの時が [hour] になる時間帯 (Etc/GMT-9 は UTC+9)。
String timeZoneWhereHourIs(int hour) {
  final offset = (hour - DateTime.now().toUtc().hour + 24) % 24;
  // Etc/GMT は符号が逆。+14 から -12 の範囲に入れる
  final o = offset > 14 ? offset - 24 : offset;
  return o == 0 ? 'Etc/GMT' : (o > 0 ? 'Etc/GMT-$o' : 'Etc/GMT+${-o}');
}

/// [ok] を満たすまで待つ。サーバーを通るので、すぐには届かない。
Future<void> eventually(bool Function() ok, {String Function()? reason}) async {
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  while (!ok()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('待っても届かなかった: ${reason?.call() ?? ''}');
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

/// 1 台の端末 (1 人)。Firebase のアプリを 1 つ持ち、その中で匿名でログインする (00 ログインの代わり)。
class Device {
  Device._(this.app, this.repo, this.writeErrors);

  final FirebaseApp app;
  final FirestoreAppRepository repo;

  /// ルールなどで拒まれた書き込み。
  final List<Object> writeErrors;

  /// watch() に流れてきたエラー (読み込みがルールで拒まれたときなど)。
  final streamErrors = <Object>[];
  final _subs = <StreamSubscription<AppData>>[];
  AppData? _latest;

  static var _count = 0;

  /// 名前の違うアプリを立てる。名前は毎回変える (前の実行のログインが端末に残っていても使わないように)。
  static Future<Device> open(String who) async {
    final name = '$who-${DateTime.now().microsecondsSinceEpoch}-${_count++}';
    final app = await Firebase.initializeApp(
      name: name,
      // バケットはアプリごとに変える。iOS の firebase_storage は、エミュレーターにつないだかを
      // バケットごとにしか覚えていないので、同じバケットの 2 つ目のアプリはエミュレーターにつながらない
      // (本番は 1 つのアプリしかないので起きない)。storage.rules はどのバケットにも同じように効く
      options: emulatorOptions.copyWith(
        storageBucket: '$emulatorProjectId-${name.toLowerCase()}.appspot.com',
      ),
    );
    await connectToEmulators(app);
    // アプリの 00 ログイン (Apple・Google) の代わり。watch() はログインしている人のデータを読む
    await FirebaseAuth.instanceFor(app: app).signInAnonymously();
    final errors = <Object>[];
    final device = Device._(
      app,
      firestoreAppRepository(app, onWriteError: (e, _) => errors.add(e)),
      errors,
    );
    // watch() が最初のデータ (ペアなし) を流す
    final first = Completer<void>();
    device._subs.add(
      device.repo.watch().listen(
        (d) {
          device._latest = d;
          if (!first.isCompleted) first.complete();
        },
        onError: (Object e) {
          device.streamErrors.add(e);
          if (!first.isCompleted) first.completeError(e);
        },
      ),
    );
    await first.future.timeout(const Duration(seconds: 20));
    return device;
  }

  /// いま画面に出ているデータ (watch() の最新)。
  AppData get now => _latest!;
  String get uid => now.uid;

  FirebaseFirestore get db => FirebaseFirestore.instanceFor(app: app);
  FirebaseStorage get storage => FirebaseStorage.instanceFor(app: app);

  /// この人の ID トークン (エミュレーターに直接聞くときに使う)。
  Future<String> idToken() async =>
      (await FirebaseAuth.instanceFor(app: app).currentUser!.getIdToken())!;

  /// Storage のエミュレーターに、この人として [owner] のバケットの [path] の写真を取りに行き、
  /// 返ってきた HTTP の状態を返す。テストではバケットをアプリごとに変えている ([open]) ので、
  /// 相手の上げた写真は、相手の FirebaseStorage ではなく、自分のログインで直接取りに行く。
  Future<int> fetchPhoto(String path, {required Device owner}) async {
    final client = HttpClient();
    try {
      final url = Uri.parse(
        'http://$emulatorHost:${EmulatorPorts.storage}/v0/b/'
        '${owner.app.options.storageBucket}/o/${Uri.encodeComponent(path)}?alt=media',
      );
      final req = await client.getUrl(url);
      req.headers.set('Authorization', 'Bearer ${await idToken()}');
      final res = await req.close();
      await res.drain<void>();
      return res.statusCode;
    } finally {
      client.close();
    }
  }

  /// watch() の最新が [ok] を満たすまで待つ。サーバーを通るので、すぐには届かない。
  Future<void> until(bool Function(AppData d) ok, {String? reason}) =>
      eventually(
        () => ok(now),
        reason: () =>
            '${reason ?? ''}\n'
            '  拒まれた書き込み: $writeErrors\n  読み込みのエラー: $streamErrors',
      );

  Future<void> close() async {
    for (final s in _subs) {
      await s.cancel();
    }
    if (Platform.isAndroid) {
      // Android では、アプリを消すと、そのあとに別の名前で作ったアプリまで
      // 「FirebaseApp was deleted」でエミュレーターにつなげなくなる。消さずにログアウトだけする
      // (名前は毎回変えるので、次のテストが前のアプリを使うことはない)
      await FirebaseAuth.instanceFor(app: app).signOut();
    } else {
      await app.delete();
    }
  }
}

/// セキュリティルールで拒まれたこと。
final Matcher deniedByRules = throwsA(
  isA<FirebaseException>().having((e) => e.code, 'code', 'permission-denied'),
);

/// テストで作るペア。ID と招待コードは毎回作る。
Pair newPair(Device owner) => Pair(
  id: newId(),
  members: [owner.uid],
  names: {owner.uid: 'さき'},
  startedOn: DateTime(2024, 4, 1),
  inviteCode: newInviteCode(),
);

Place place(Device by, String id) => Place(
  updatedAt: DateTime(2024, 5, 1, 10),
  id: id,
  name: 'カフェ',
  tag: PlaceTag.food,
  addedBy: by.uid,
  createdAt: DateTime(2024, 5, 1, 10),
  address: '鎌倉',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final devices = <Device>[];
  Future<Device> device(String who) async {
    final d = await Device.open(who);
    devices.add(d);
    return d;
  }

  /// さきがペアを作り、けんたが招待コードで加わる (本物の joinPair を通る)。
  Future<(Device, Device, Pair)> paired() async {
    final saki = await device('saki');
    final pair = newPair(saki);
    await saki.repo.createPair(pair);
    await saki.until((d) => d.pair != null, reason: 'さきのペア');
    final kenta = await device('kenta');
    await kenta.repo.joinPair(code: pair.inviteCode, myName: 'けんた');
    await kenta.until((d) => d.pair?.isComplete ?? false, reason: 'けんたが加わる');
    await saki.until((d) => d.pair!.isComplete, reason: 'さきの側にけんたが届く');
    return (saki, kenta, pair);
  }

  setUp(clearEmulators);
  tearDown(() async {
    // 端末は先に閉じて外す (確かめが落ちても、次のテストに前の端末が残って、同じ失敗が続かないように)
    final used = [...devices];
    devices.clear();
    for (final d in used) {
      await d.close();
    }
    // どの端末の書き込みも、ルールで拒まれていない (アプリが書く形がルールに合っている)
    for (final d in used) {
      expect(d.writeErrors, isEmpty, reason: 'ルールで拒まれた書き込み (${d.app.name})');
    }
  });

  testWidgets('週末の案 (本物の関数): 駅を探して設定すると案ができ、相手にも届く。この案で行くと、3 か所を持つ予定がふたりに届く', (
    t,
  ) async {
    final (saki, kenta, _) = await paired();
    // 材料 (サーバーだけが書く)。会期は今日の前後 30 日にする
    String day(int offset) => ymd(DateTime.now().add(Duration(days: offset)));
    const at = (lat: 35.68, lng: 139.8);
    await adminSet('stations/kiyosumi', {
      'name': '清澄白河',
      'kana': 'きよすみしらかわ',
      'regionId': 'tokyo',
      'lat': 35.6823,
      'lng': 139.7985,
    });
    for (final (id, name, genre, dLat) in [
      ('s-museum', '汐見区立美術館', 'art', 0.0),
      ('s-cafe', '珈琲 汐見', 'cafe', 0.003),
      ('s-bakery', 'ベーカリー 小名木', 'food', -0.003),
      ('s-gallery', 'ギャラリー 深川', 'art', 0.002),
      ('s-tea', '茶房 木場', 'cafe', -0.002),
    ]) {
      await adminSet('spots/$id', {
        'regionId': 'tokyo',
        'name': name,
        'genre': genre,
        'lat': at.lat + dLat,
        'lng': at.lng,
        'isTrending': false,
        'area': '清澄白河',
      });
    }
    await adminSet('events/e1', {
      'regionId': 'tokyo',
      'status': 'published',
      'title': '紙と光',
      'genre': 'art',
      'spotId': 's-museum',
      'venueName': '汐見区立美術館',
      'startsOn': day(-30),
      'endsOn': day(30),
      'closedDates': <Object?>[],
      'priceYen': 1200,
      'requiresReservation': false,
      'lat': at.lat,
      'lng': at.lng,
      'area': '清澄白河',
    });

    FirebaseWeekendService service(Device d) => FirebaseWeekendService(
      db: d.db,
      call: (name, data) async => (await FirebaseFunctions.instanceFor(
        app: d.app,
        region: functionsRegion,
      ).httpsCallable(name).call<Object?>(data)).data,
    );
    final mine = service(saki), theirs = service(kenta);

    // 駅はログインした人なら探せる。カタカナでも読みで見つかる
    expect((await mine.searchStations('キヨスミ')).map((s) => s.id), ['kiyosumi']);
    expect((await mine.searchStations('清澄')).single.name, '清澄白河');

    // 関数は日本時間で「今週末」を決める (functions.ts の TIME_ZONE)。CI のエミュレーターの端末は UTC なので、
    // 日本時間の今日から求める。端末の今日を使うと、UTC の日曜 15 時〜24 時 (日本ではもう月曜) に、前の週末を見てしまう
    final jst = DateTime.now().toUtc().add(const Duration(hours: 9));
    final weekId = ymd(weekendSaturday(DateTime(jst.year, jst.month, jst.day)));
    final seen = <WeekendState>[];
    final sub = theirs
        .watch(pairId: kenta.now.pair!.id, weekId: weekId)
        .listen(seen.add);
    // 途中で落ちても購読を残さない (残ると、ペアのデータが消えたあとに読めないエラーが、次のテストに出る)
    addTearDown(sub.cancel);
    expect(
      await mine.saveSettings(
        stationId: 'kiyosumi',
        genres: const [Genre.art, Genre.cafe],
      ),
      isTrue,
      reason: 'はじめての保存で、その場で今週末の案を作る',
    );
    await eventually(
      () => seen.lastOrNull?.suggestion != null,
      reason: () => 'けんたに案が届く: $seen',
    );
    final s = seen.last.suggestion!;
    expect(seen.last.settings!.genres[saki.uid], [Genre.art, Genre.cafe]);
    expect(s.stops.where((x) => x.isMain), hasLength(1));

    await theirs.accept(weekId: weekId);
    for (final d in [saki, kenta]) {
      await d.until(
        (data) => data.plans.any((p) => p.suggestionId == weekId),
        reason: '案から作った予定が届く (${d.app.name})',
      );
      final plan = d.now.plans.singleWhere((p) => p.suggestionId == weekId);
      expect(plan.title, s.title);
      expect(plan.date, s.date);
      expect(plan.stops.map((x) => x.name), s.stops.map((x) => x.name));
      expect(plan.location, isNotNull);
    }
    await eventually(
      () => seen.last.suggestion?.accepted ?? false,
      reason: () => '決めたことが届く',
    );
    // 二重に押しても、予定は 1 つ
    await mine.accept(weekId: weekId);
    expect(
      (await saki.db
              .collection('pairs/${saki.now.pair!.id}/plans')
              .get(const GetOptions(source: Source.server)))
          .size,
      1,
    );
  });

  testWidgets('ペアを作ると、ルールを通ってペア・招待コード・自分のペアが書かれる。招待コードはだれも読めない', (t) async {
    final saki = await device('saki');
    expect(saki.now.pair, isNull);
    final pair = newPair(saki);
    await saki.repo.createPair(pair);
    await saki.until((d) => d.pair != null);

    // サーバーに届いたものを読む (キャッシュではなく)
    final user = await saki.db
        .doc('users/${saki.uid}')
        .get(const GetOptions(source: Source.server));
    expect(user.data(), {'pairId': pair.id});
    final pairDoc = await saki.db
        .doc('pairs/${pair.id}')
        .get(const GetOptions(source: Source.server));
    // 招待コードを発行した時刻は、サーバーの時刻 (ルールも request.time との一致を求める)
    final issuedAt = pairDoc.data()!['inviteIssuedAt'];
    expect(issuedAt, isA<Timestamp>());
    expect(
      (issuedAt as Timestamp).toDate().difference(DateTime.now()).abs(),
      lessThan(const Duration(minutes: 5)),
    );
    expect(
      {...pairDoc.data()!}..remove('inviteIssuedAt'),
      {...pair.toJson()}..remove('id'),
    );
    // 招待コードの索引は、作った本人にも読めない (総当たりで探せないように)
    await expectLater(
      saki.db
          .doc('invites/${pair.inviteCode}')
          .get(const GetOptions(source: Source.server)),
      throwsA(
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'permission-denied',
        ),
      ),
    );
  });

  testWidgets('招待コードで加わると (本物の joinPair)、互いの変更が相手に届き、消すと相手からも消える', (t) async {
    final saki = await device('saki');
    final pair = newPair(saki);
    await saki.repo.createPair(pair);
    await saki.until((d) => d.pair != null);
    await saki.repo.addPlace(place(saki, 'p1'));

    final kenta = await device('kenta');
    // 小文字・前後の空白があっても加われる
    await kenta.repo.joinPair(
      code: ' ${pair.inviteCode.toLowerCase()} ',
      myName: 'けんた',
    );
    await kenta.until((d) => d.places.length == 1, reason: '加わる前に貯めていた場所');
    expect(kenta.now.pair!.members, [saki.uid, kenta.uid]);
    expect(kenta.now.pair!.names, {saki.uid: 'さき', kenta.uid: 'けんた'});
    await saki.until((d) => d.pair!.isComplete);

    await kenta.repo.addPlan(
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'plan1',
        title: 'カフェ',
        date: DateTime(2024, 5, 4),
        createdBy: kenta.uid,
        placeIds: ['p1'],
      ),
    );
    await kenta.repo.addMemory(
      Memory(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'm1',
        title: '水族館',
        date: DateTime(2024, 4, 20),
        createdBy: kenta.uid,
      ),
    );
    final birthday = SpecialDay(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: 'sd1',
      kind: SpecialDayKind.birthday,
      title: 'けんた',
      date: DateTime(1998, 8, 1),
      createdBy: kenta.uid,
    );
    await kenta.repo.addSpecialDay(birthday);
    await saki.until(
      (d) =>
          d.plans.length == 1 &&
          d.memories.length == 1 &&
          d.specialDays.length == 1,
      reason: 'けんたの予定・思い出・誕生日',
    );
    expect(saki.now.plans.single.date, DateTime(2024, 5, 4));

    // 相手が作ったものも直せて、消せる
    await saki.repo.updateSpecialDay(birthday.copyWith(title: 'ケンタ'));
    await kenta.until((d) => d.specialDays.single.title == 'ケンタ');
    await saki.repo.deletePlan('plan1');
    await saki.repo.deleteMemory('m1');
    await saki.repo.deletePlace('p1');
    await saki.repo.deleteSpecialDay('sd1');
    await kenta.until(
      (d) =>
          d.plans.isEmpty &&
          d.memories.isEmpty &&
          d.places.isEmpty &&
          d.specialDays.isEmpty,
      reason: '消したものが相手からも消える',
    );
  });

  testWidgets('アプリの状態 (AppController) にも相手の変更が届く', (t) async {
    final saki = await device('saki');
    final c = ProviderContainer(overrides: testOverrides(repo: saki.repo));
    addTearDown(c.dispose);
    AppData state() => c.read(appControllerProvider).requireValue;
    final ctrl = c.read(appControllerProvider.notifier);
    await c.read(appControllerProvider.future);

    await ctrl.createPair(
      myName: 'さき',
      birthday: DateTime(1998, 6, 1),
      startedOn: DateTime(2024, 4, 1),
    );
    final pair = state().pair!;
    final kenta = await device('kenta');
    await kenta.repo.joinPair(code: pair.inviteCode, myName: 'けんた');
    await kenta.until((d) => d.pair?.isComplete ?? false);
    await kenta.repo.addPlace(place(kenta, 'p1'));

    // ペアを作ったあとに相手が加わり、足した場所が、さきのアプリの状態に届く
    await eventually(
      () => state().pair!.isComplete && state().places.length == 1,
      reason: () => '相手の参加と場所 (${state().places.length} 件)',
    );
  });

  testWidgets('別のペアの人のアプリには、こちらのデータが一切流れない。直接読もうとしても拒まれる', (t) async {
    final (saki, kenta, pair) = await paired();
    final eve = await device('eve');
    final evePair = newPair(eve);
    await eve.repo.createPair(evePair);
    await eve.until((d) => d.pair != null);

    // さきとけんたのペアに、アプリが置くものを一通り置く
    await saki.repo.addPlace(place(saki, 'p1'));
    await saki.repo.addPlan(
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'plan1',
        title: '水族館',
        date: DateTime(2024, 5, 4),
        createdBy: saki.uid,
      ),
    );
    await saki.repo.addMemory(
      Memory(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'm1',
        title: '水族館',
        date: DateTime(2024, 4, 20),
        createdBy: saki.uid,
      ),
    );
    await saki.repo.addSpecialDay(
      SpecialDay(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'sd1',
        kind: SpecialDayKind.birthday,
        title: 'さき',
        date: DateTime(1999, 5, 4),
        createdBy: saki.uid,
      ),
    );
    await saki.repo.setBusyDays({DateTime(2024, 5, 5)});
    await saki.repo.answerQuestion(
      Answer(
        questionId: 'q001',
        uid: saki.uid,
        text: '白浜の海',
        answeredAt: DateTime(2024, 5, 1, 20),
      ),
    );
    await eve.repo.addPlace(place(eve, 'e1'));
    await kenta.until(
      (d) =>
          d.places.length == 1 &&
          d.plans.length == 1 &&
          d.memories.length == 1 &&
          d.specialDays.length == 1 &&
          d.busy.containsKey(saki.uid) &&
          d.questionProgress.containsKey('q001'),
      reason: 'ペアの相手には届く (届かないせいで下が通るのではないことを確かめる)',
    );
    await eve.until((d) => d.places.length == 1);
    // 漏れて届くなら、このくらいの間に届く
    await Future<void>.delayed(const Duration(seconds: 1));

    // イブの画面には、イブのペアのものだけ
    expect(eve.now.pair!.id, evePair.id);
    expect(eve.now.pair!.members, [eve.uid]);
    expect(eve.now.places.map((p) => p.id), ['e1']);
    expect(eve.now.plans, isEmpty);
    expect(eve.now.memories, isEmpty);
    expect(eve.now.specialDays, isEmpty);
    expect(eve.now.busy, isEmpty);
    expect(eve.now.answers, isEmpty);
    expect(eve.now.questionProgress, isEmpty);
    // さきの画面にも、イブのものは出ない
    expect(saki.now.places.map((p) => p.id), ['p1']);

    // イブが本物の SDK で直接読もうとしても、サーバーが拒む
    const server = GetOptions(source: Source.server);
    final theirs = eve.db.doc('pairs/${pair.id}');
    await expectLater(theirs.get(server), deniedByRules);
    for (final c in [
      'places',
      'plans',
      'memories',
      'specialDays',
      'busy',
      'questions',
      'suggestions',
    ]) {
      await expectLater(theirs.collection(c).get(server), deniedByRules);
      await expectLater(eve.db.collectionGroup(c).get(server), deniedByRules);
    }
    await expectLater(
      theirs.collection('answers').doc('q001_${saki.uid}').get(server),
      deniedByRules,
    );
    await expectLater(
      eve.db.doc('users/${saki.uid}').get(server),
      deniedByRules,
    );
    await expectLater(eve.db.collection('pairs').get(server), deniedByRules);
    await expectLater(
      theirs.collection('places').doc('x').set({'name': '書き込み'}),
      deniedByRules,
    );

    // 自分の users の pairId を人のペアに書き換えることもできない (自分が入っているペアしか書けない。
    // docs/security.md)。書き換えられないので、アプリが人のペアを読みに行くこともない
    await expectLater(
      eve.db.doc('users/${eve.uid}').set({'pairId': pair.id}),
      deniedByRules,
    );
    expect(eve.now.places.map((p) => p.id), isNot(contains('p1')));
    expect(eve.now.pair?.id, isNot(pair.id));
  });

  testWidgets('通知 (Functions): 相手が続けて保存すると、1 つの通知にまとめて件数を増やす', (t) async {
    final (saki, kenta, _) = await paired();
    // けんたの時間帯を昼にする (夜だと朝まで待たせるので)
    await kenta.db.doc('users/${kenta.uid}').set({
      'notifications': {'lang': 'ja', 'timeZone': timeZoneWhereHourIs(12)},
    }, SetOptions(merge: true));
    await saki.repo.addPlace(place(saki, 'p1'));
    await saki.repo.addPlace(place(saki, 'p2'));

    Map<String, Object?>? state;
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (true) {
      state = await adminGet('users/${kenta.uid}/notifyState/placeSaved');
      final count = (state?['count'] as Map?)?['integerValue'];
      if (count == '2') break;
      if (DateTime.now().isAfter(deadline)) fail('まとめた件数が 2 にならない: $state');
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    expect((state!['firstPlace']! as Map)['stringValue'], 'カフェ');
    // 保存した本人 (さき) には送らない
    expect(await adminGet('users/${saki.uid}/notifyState/placeSaved'), isNull);
  });

  testWidgets('通知 (Functions): 受け取る人の時間帯で夜なら、送らずに朝まで取っておく', (t) async {
    final (saki, kenta, _) = await paired();
    await kenta.db.doc('users/${kenta.uid}').set({
      'notifications': {'lang': 'ja', 'timeZone': timeZoneWhereHourIs(23)},
    }, SetOptions(merge: true));
    await saki.repo.addPlan(
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'plan1',
        title: '水族館',
        date: DateTime(2024, 5, 4),
        createdBy: saki.uid,
      ),
    );
    final client = HttpClient();
    addTearDown(client.close);
    // 朝まで取っておく通知 (notifyQueue) に、予定の知らせが入る
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (true) {
      final req = await client.getUrl(
        Uri.parse(
          'http://$emulatorHost:${EmulatorPorts.firestore}/v1/projects/$emulatorProjectId/databases/(default)/documents/users/${kenta.uid}/notifyQueue',
        ),
      );
      req.headers.set('Authorization', 'Bearer owner');
      final body = await (await req.close()).transform(utf8.decoder).join();
      final docs =
          (jsonDecode(body) as Map<String, Object?>)['documents'] as List?;
      final kinds = [
        for (final d in docs ?? const [])
          (((d as Map)['fields'] as Map)['kind'] as Map)['stringValue'],
      ];
      if (kinds.contains('planAdded')) break;
      if (DateTime.now().isAfter(deadline)) fail('朝まで取っておく通知に入らない: $kinds');
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  });

  testWidgets('joinPair が断ると、理由がアプリのエラーになる', (t) async {
    final (saki, _, pair) = await paired();

    Matcher joinError(PairJoinError error) => throwsA(
      isA<PairJoinException>().having((e) => e.error, 'error', error),
    );
    final eve = await device('eve');
    // ない招待コード
    await expectLater(
      eve.repo.joinPair(code: 'ZZZZ22', myName: 'イブ'),
      joinError(PairJoinError.notFound),
    );
    // 使った招待コード (加わったら消える)
    await expectLater(
      eve.repo.joinPair(code: pair.inviteCode, myName: 'イブ'),
      joinError(PairJoinError.notFound),
    );
    // もう別のペアに入っている人は、ほかのペアに加われない
    final eveDevice = await device('eve2');
    final evePair = newPair(eveDevice);
    await eveDevice.repo.createPair(evePair);
    await eveDevice.until((d) => d.pair != null);
    await expectLater(
      saki.repo.joinPair(code: evePair.inviteCode, myName: 'さき'),
      joinError(PairJoinError.alreadyPaired),
    );
  });

  testWidgets('招待コードを再発行すると、古いコードでは加われず、新しいコードで加われる', (t) async {
    final saki = await device('saki');
    final pair = newPair(saki);
    await saki.repo.createPair(pair);
    await saki.until((d) => d.pair != null);
    final newCode = newInviteCode();
    await saki.repo.reissueInviteCode(
      oldCode: pair.inviteCode,
      newCode: newCode,
    );
    await saki.until(
      (d) => d.pair!.inviteCode == newCode && d.pair!.inviteIssuedAt != null,
      reason: '新しいコード',
    );

    final kenta = await device('kenta');
    await expectLater(
      kenta.repo.joinPair(code: pair.inviteCode, myName: 'けんた'),
      throwsA(
        isA<PairJoinException>().having(
          (e) => e.error,
          'error',
          PairJoinError.notFound,
        ),
      ),
    );
    await kenta.repo.joinPair(code: newCode, myName: 'けんた');
    await kenta.until((d) => d.pair?.isComplete ?? false, reason: 'けんたが加わる');
    // 相手が加わったあとは、再発行できない (ルールで拒まれる)
    await expectLater(
      saki.db.doc('pairs/${pair.id}').update({
        'inviteCode': newInviteCode(),
        'inviteIssuedAt': FieldValue.serverTimestamp(),
      }),
      deniedByRules,
    );
  });

  testWidgets('作るときは作った時刻と直した時刻にサーバーの時刻が入り、直すときは直した時刻だけが変わる', (t) async {
    final (saki, kenta, pair) = await paired();
    // 端末の時刻を 2000 年にしても、ルールはサーバーの時刻 (request.time) しか受け付けない
    final old = DateTime(2000);
    await saki.repo.addPlace(
      Place(
        id: 'p1',
        name: 'カフェ',
        tag: PlaceTag.food,
        addedBy: saki.uid,
        createdAt: old,
        updatedAt: old,
      ),
    );
    await saki.repo.addPlan(
      Plan(
        id: 'plan1',
        title: '鎌倉',
        date: DateTime(2024, 5, 4),
        createdBy: saki.uid,
        createdAt: old,
        updatedAt: old,
      ),
    );
    await saki.repo.addMemory(
      Memory(
        id: 'm1',
        title: '花火',
        date: DateTime(2024, 4, 20),
        createdBy: saki.uid,
        createdAt: old,
        updatedAt: old,
      ),
    );
    await saki.repo.addSpecialDay(
      SpecialDay(
        id: 'sd1',
        kind: SpecialDayKind.other,
        title: '初めて会った日',
        date: DateTime(2023, 12, 24),
        createdBy: saki.uid,
        createdAt: old,
        updatedAt: old,
      ),
    );
    // 相手の端末に届く (さきの書き込みがサーバーに届いたことの確かめにもなる)
    await kenta.until(
      (d) =>
          d.places.length == 1 &&
          d.plans.length == 1 &&
          d.memories.length == 1 &&
          d.specialDays.length == 1,
      reason: '作ったものが届く',
    );
    for (final d in [
      kenta.now.places.single,
      kenta.now.plans.single,
      kenta.now.memories.single,
      kenta.now.specialDays.single,
    ]) {
      final (created, updated) = switch (d) {
        Place(:final createdAt, :final updatedAt) => (createdAt, updatedAt),
        Plan(:final createdAt, :final updatedAt) => (createdAt, updatedAt),
        Memory(:final createdAt, :final updatedAt) => (createdAt, updatedAt),
        SpecialDay(:final createdAt, :final updatedAt) => (
          createdAt,
          updatedAt,
        ),
        _ => throw StateError('対象外'),
      };
      expect(created.year, greaterThan(2000), reason: '$d');
      expect(updated, created, reason: '作るときは同じサーバーの時刻 ($d)');
    }

    // サーバーに届いた形 (Timestamp) を読む
    Future<Map<String, Object?>> server(String path) async =>
        (await saki.db
                .doc('pairs/${pair.id}/$path')
                .get(const GetOptions(source: Source.server)))
            .data()!;
    final before = await server('places/p1');
    expect(before['createdAt'], isA<Timestamp>());
    expect(before['updatedAt'], isA<Timestamp>());
    expect(before['createdAt'], before['updatedAt']);

    // 直すと、直した時刻だけが進む
    await saki.repo.updatePlace(place(saki, 'p1').copyWith(name: '海辺のカフェ'));
    await kenta.until(
      (d) => d.places.single.name == '海辺のカフェ',
      reason: '直したものが届く',
    );
    final after = await server('places/p1');
    expect(after['createdAt'], before['createdAt']);
    expect(
      (after['updatedAt']! as Timestamp).compareTo(
        before['updatedAt']! as Timestamp,
      ),
      greaterThan(0),
    );
  });

  testWidgets('解除すると、時刻はサーバーの時刻で書かれて相手に届き、そのあとペアには書けない', (t) async {
    final (saki, kenta, pair) = await paired();
    await saki.repo.addPlace(place(saki, 'p1'));
    // 書き込みは完了を待たないので、解除より先にサーバーに届いたことを、相手に届くことで確かめる
    // (Android では、続けて書いた解除が先に効き、場所の保存がルールで拒まれることがあった)
    await kenta.until((d) => d.places.length == 1, reason: '解除の前に場所が届く');

    // 端末の時刻を 2000 年にしても、ルールはサーバーの時刻 (request.time) しか受け付けない
    await saki.repo.unpair(at: DateTime(2000));
    await kenta.until((d) => d.pair!.isUnpaired, reason: '相手に解除が届く');
    expect(kenta.now.pair!.unpairedBy, saki.uid);
    expect(kenta.now.pair!.unpairedAt!.year, greaterThan(2000));
    final doc = await kenta.db
        .doc('pairs/${pair.id}')
        .get(const GetOptions(source: Source.server));
    expect(doc.data()!['unpairedAt'], isA<Timestamp>());

    // 解除したあとの書き込みは、ルールで拒まれる (アプリは書く操作を出さないが、出してもサーバーが止める)
    await kenta.repo.addPlace(place(kenta, 'p2'));
    final deadline = DateTime.now().add(const Duration(seconds: 15));
    while (kenta.writeErrors.isEmpty && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(
      kenta.writeErrors.single,
      isA<FirebaseException>().having(
        (e) => e.code,
        'code',
        'permission-denied',
      ),
    );
    // 拒まれた書き込みは、画面からも戻る
    await kenta.until((d) => d.places.length == 1, reason: '拒まれた場所が消える');
    kenta.writeErrors.clear();

    // ペアから抜けると、自分だけペアリングの前に戻る。ペアのデータは残る (30 日後に Cloud Functions が消す)
    await saki.repo.leavePair();
    await saki.until((d) => d.pair == null);
    expect(kenta.now.places, hasLength(1));
  });

  testWidgets('アカウントの削除 (本物の deleteAccount): 解除して自分の投稿と情報を消し、相手の投稿は残す', (
    t,
  ) async {
    final (saki, kenta, pair) = await paired();
    // さきの投稿 (消える) と、けんたの投稿 (残る)
    await saki.repo.addPlace(place(saki, 'sakiPlace'));
    await saki.repo.addPlan(
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'sakiPlan',
        title: '水族館',
        date: DateTime(2024, 5, 4),
        createdBy: saki.uid,
      ),
    );
    await saki.repo.setBusyDays({DateTime(2024, 5, 5)});
    await kenta.repo.addPlace(place(kenta, 'kentaPlace'));
    await kenta.until((d) => d.places.length == 2, reason: 'さきの場所が届く');
    await saki.until((d) => d.places.length == 2, reason: 'けんたの場所が届く');
    await kenta.until((d) => d.plans.length == 1 && d.busy.isNotEmpty);
    final sakiUid = saki.uid;

    await FirebaseFunctions.instanceFor(
      app: saki.app,
      region: functionsRegion,
    ).httpsCallable('deleteAccount').call<Object?>();

    // けんたの側: ペアは、さきが解除したことになり、さきの投稿・呼び名は消え、けんたの場所は残る
    await kenta.until(
      (d) =>
          d.pair!.isUnpaired &&
          d.places.length == 1 &&
          d.plans.isEmpty &&
          d.busy.isEmpty,
      reason: 'さきの投稿が消える',
    );
    expect(kenta.now.pair!.unpairedBy, sakiUid);
    expect(kenta.now.pair!.names.containsKey(sakiUid), isFalse);
    expect(kenta.now.places.single.id, 'kentaPlace');
    // さきの情報 (users/{uid}) も Authentication のアカウントもない
    expect(await adminGet('users/$sakiUid'), isNull);
    await expectLater(
      FirebaseAuth.instanceFor(app: saki.app).currentUser!.reload(),
      throwsA(isA<FirebaseAuthException>()),
    );
    // さきは読めなくなるので、読み込みのエラーは気にしない
    saki.streamErrors.clear();
  });

  testWidgets('アカウントの削除: 相手が加わる前なら、ペアも招待コードもすぐに消す', (t) async {
    final saki = await device('saki');
    final pair = newPair(saki);
    await saki.repo.createPair(pair);
    await saki.until((d) => d.pair != null);
    await saki.repo.addPlace(place(saki, 'p1'));
    await saki.until((d) => d.places.length == 1);

    await FirebaseFunctions.instanceFor(
      app: saki.app,
      region: functionsRegion,
    ).httpsCallable('deleteAccount').call<Object?>();

    expect(await adminGet('pairs/${pair.id}'), isNull);
    expect(await adminGet('pairs/${pair.id}/places/p1'), isNull);
    expect(await adminGet('invites/${pair.inviteCode}'), isNull);
    // 消したコードでは、だれも加われない
    final kenta = await device('kenta');
    await expectLater(
      kenta.repo.joinPair(code: pair.inviteCode, myName: 'けんた'),
      throwsA(anything),
    );
    saki.streamErrors.clear();
  });

  testWidgets('「予定あり」の日は自分の分だけ書け、相手に届く。null で消す', (t) async {
    final (saki, kenta, pair) = await paired();
    await saki.repo.setBusyDays({DateTime(2024, 5, 5), DateTime(2024, 5, 4)});
    await kenta.until((d) => d.busy[saki.uid]?.length == 2);
    expect(kenta.now.busy[saki.uid], {
      DateTime(2024, 5, 4),
      DateTime(2024, 5, 5),
    });

    // 相手の分の文書は書けない (アプリは書かないが、ルールが止めることを確かめる)
    await expectLater(
      kenta.db.doc('pairs/${pair.id}/busy/${saki.uid}').set({
        'days': <String>[],
      }),
      throwsA(
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'permission-denied',
        ),
      ),
    );

    await kenta.repo.setBusyDays({DateTime(2024, 5, 11)});
    await saki.repo.setBusyDays(null);
    await saki.until(
      (d) => d.busy.length == 1 && d.busy.containsKey(kenta.uid),
    );
    await kenta.until((d) => !d.busy.containsKey(saki.uid));
  });

  testWidgets('答え合わせ: 相手の答えは自分が答えるまで読めず、ふたりとも答えると両方に届く', (t) async {
    final (saki, kenta, pair) = await paired();
    await saki.repo.answerQuestion(
      Answer(
        questionId: 'q001',
        uid: saki.uid,
        text: '白浜の海',
        answeredAt: DateTime(2024, 5, 1, 20),
      ),
    );
    // 相手には「答えた」ことだけが届く
    await kenta.until((d) => d.questionProgress['q001']?[saki.uid] != null);
    expect(kenta.now.answers, isEmpty);
    // 答える前に直接読もうとしても、ルールが止める
    await expectLater(
      kenta.db
          .doc('pairs/${pair.id}/answers/q001_${saki.uid}')
          .get(const GetOptions(source: Source.server)),
      throwsA(
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'permission-denied',
        ),
      ),
    );

    await kenta.repo.answerQuestion(
      Answer(
        questionId: 'q001',
        uid: kenta.uid,
        text: 'おばあちゃんちの川',
        answeredAt: DateTime(2024, 5, 2, 8),
      ),
    );
    final both = {saki.uid: '白浜の海', kenta.uid: 'おばあちゃんちの川'};
    await kenta.until(
      (d) => d.answers.length == 2,
      reason: '自分の答えがサーバーに届いてから、相手の答えを読む',
    );
    expect({for (final a in kenta.now.answers) a.uid: a.text}, both);
    await saki.until((d) => d.answers.length == 2, reason: '相手の答えがさきに届く');
    expect({for (final a in saki.now.answers) a.uid: a.text}, both);
    expect(saki.now.questionProgress['q001']!.keys.toSet(), both.keys.toSet());
  });

  testWidgets('呼び名・付き合った日は、その項目だけを書き換え、相手に届く', (t) async {
    final (saki, kenta, _) = await paired();
    await saki.repo.updatePair(myName: 'さきちゃん');
    await kenta.repo.updatePair(startedOn: DateTime(2024, 3, 31));
    await saki.until((d) => d.pair!.startedOn == DateTime(2024, 3, 31));
    await kenta.until((d) => d.pair!.names[saki.uid] == 'さきちゃん');
    expect(kenta.now.pair!.names[kenta.uid], 'けんた');
  });

  testWidgets(
    '思い出の写真は Storage に上がり、相手も取れ、手元になければ取ってこられる。ペアでない人は取れない。思い出から外すと Cloud Functions が消す',
    (t) async {
      final (saki, kenta, pair) = await paired();
      final tmp = Directory.systemTemp.createTempSync('photos');
      addTearDown(() => tmp.delete(recursive: true));
      final source = File('${tmp.path}/beach.jpg')
        ..writeAsBytesSync(List<int>.generate(1024, (i) => i % 256));

      // 写真は端末で暗号化して上げる。ふたりは同じ写真の鍵を持つ (本番は招待のメッセージで渡す)
      final photoKeys = MemoryPhotoKeyStore({pair.id: newPhotoKey()});
      final uploadErrors = <Object>[];
      final sakiPhotos = FirebasePhotoStore(
        Directory('${tmp.path}/saki')..createSync(),
        saki.storage,
        photoKeys,
        onError: (e, _) => uploadErrors.add(e),
      );
      final paths = await sakiPhotos.import(
        pairId: pair.id,
        memoryId: 'm1',
        sources: [source.path],
      );
      // 名前は写真ごとの ID (ふたりが同時に足しても重ならない)
      expect(paths.single, startsWith('pairs/${pair.id}/memories/m1/'));
      expect(isStoragePhotoPath(paths.single), isTrue);

      // 上げ終わるのを待たない作りなので、相手が取れるようになるまで待つ
      final deadline = DateTime.now().add(const Duration(seconds: 15));
      while (await kenta.fetchPhoto(paths.single, owner: saki) != 200) {
        if (DateTime.now().isAfter(deadline)) {
          fail('相手が写真を取れない。上げたときのエラー: $uploadErrors');
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }

      // 手元にない写真は Storage から取ってくる (機種変更したあとなど)。中身が上げたものと同じ
      final otherPhone = FirebasePhotoStore(
        Directory('${tmp.path}/saki2')..createSync(),
        saki.storage,
        photoKeys,
      );
      final got = await otherPhone.open(paths.single);
      expect(got.readAsBytesSync(), source.readAsBytesSync());

      // ペアでない人には、storage.rules が Firestore の members を見て断る
      final eve = await device('eve');
      expect(await eve.fetchPhoto(paths.single, owner: saki), 403);
      expect(uploadErrors, isEmpty);

      // アプリからは Storage の写真を消せない (storage.rules)
      await expectLater(
        saki.storage.ref(paths.single).delete(),
        throwsA(isA<FirebaseException>()),
      );

      // 思い出から外すと、その変更がサーバーに届いたあとで Cloud Functions (cleanUpMemoryPhotos) が消す。
      // 関数は既定のバケットを見る (本番はアプリも同じバケット)。このテストはアプリごとにバケットを
      // 分けているので、ここだけ既定のバケットに上げる (使うのはこのアプリだけなので、エミュレーターにつながる)
      final shared = FirebaseStorage.instanceFor(
        app: saki.app,
        bucket: '$emulatorProjectId.appspot.com',
      );
      await shared.useStorageEmulator(emulatorHost, EmulatorPorts.storage);
      final sharedPhotos = FirebasePhotoStore(
        Directory('${tmp.path}/saki3')..createSync(),
        shared,
        photoKeys,
        onError: (e, _) => uploadErrors.add(e),
      );
      final removed = (await sharedPhotos.import(
        pairId: pair.id,
        memoryId: 'm1',
        sources: [source.path],
      )).single;
      await sharedPhotos.retryUploads();
      expect(uploadErrors, isEmpty);
      await shared.ref(removed).getMetadata(); // 上がっている
      final memory = Memory(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'm1',
        title: '海',
        date: DateTime(2024, 4, 20),
        createdBy: saki.uid,
        photos: [removed],
      );
      await saki.repo.addMemory(memory);
      await kenta.until((d) => d.memories.any((m) => m.photos.isNotEmpty));
      await saki.repo.updateMemory(
        Memory(
          createdAt: memory.createdAt,
          updatedAt: memory.updatedAt,
          id: 'm1',
          title: '海',
          date: memory.date,
          createdBy: saki.uid,
        ),
        removedPhotos: [removed],
      );
      Future<bool> exists() async {
        try {
          await shared.ref(removed).getMetadata();
          return true;
        } on FirebaseException catch (e) {
          if (e.code == 'object-not-found') return false;
          rethrow;
        }
      }

      final gone = DateTime.now().add(const Duration(seconds: 20));
      while (await exists()) {
        if (DateTime.now().isAfter(gone)) {
          fail('外した写真が Storage から消えない');
        }
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    },
  );
}
