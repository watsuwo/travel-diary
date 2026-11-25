import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/app_lock_store.dart';
import 'data/app_repository.dart';
import 'data/photo_store.dart';
import 'state/app_controller.dart';
import 'state/app_lock_controller.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final docs = await getApplicationDocumentsDirectory();
  runApp(
    ProviderScope(
      overrides: [
        appRepositoryProvider.overrideWithValue(LocalAppRepository(prefs)),
        photoStoreProvider.overrideWithValue(PhotoStore(docs)),
        appLockStoreProvider.overrideWithValue(LocalAppLockStore(prefs)),
      ],
      child: const OdekakeApp(),
    ),
  );
}
