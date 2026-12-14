import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/app_lock_store.dart';
import 'data/app_repository.dart';
import 'data/calendar_sync_store.dart';
import 'data/plan_sync_store.dart';
import 'data/hint_store.dart';
import 'data/list_settings_store.dart';
import 'data/notification_settings_store.dart';
import 'data/firebase_setup.dart';
import 'data/photo_store.dart';
import 'state/app_controller.dart';
import 'state/app_lock_controller.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 入れているフォントのライセンスを、ライセンスの一覧に載せる
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Noto Sans JP',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
    yield LicenseEntryWithLineBreaks(const [
      'Barlow Condensed',
    ], await rootBundle.loadString('assets/fonts/OFL-BarlowCondensed.txt'));
  });
  final docs = await getApplicationDocumentsDirectory();
  final prefs = await SharedPreferences.getInstance();
  final overrides = [
    if (useFirebase)
      ...await firebaseOverrides(docs)
    else ...[
      appRepositoryProvider.overrideWithValue(LocalAppRepository(prefs)),
      photoStoreProvider.overrideWithValue(LocalPhotoStore(docs)),
    ],
    // アプリロックは端末ごとの設定なので、Firebase につないでも端末に保存する
    appLockStoreProvider.overrideWithValue(LocalAppLockStore(prefs)),
    // 端末カレンダーの読み取りの設定も端末ごと
    calendarSyncStoreProvider.overrideWithValue(LocalCalendarSyncStore(prefs)),
    // 予定の同期の設定と、写した予定の記録も端末ごと (サーバーには送らない)
    planSyncStoreProvider.overrideWithValue(LocalPlanSyncStore(prefs)),
    // 閉じた案内の記録も端末ごと
    hintStoreProvider.overrideWithValue(LocalHintStore(prefs)),
    // 一覧の並べ替えも端末ごと
    listSettingsStoreProvider.overrideWithValue(LocalListSettingsStore(prefs)),
    // 通知の設定も端末ごと (Firebase につないだ版はサーバーにも写す)
    notificationSettingsStoreProvider.overrideWithValue(
      LocalNotificationSettingsStore(prefs),
    ),
  ];
  runApp(ProviderScope(overrides: overrides, child: const OdekakeApp()));
}
