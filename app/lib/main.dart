import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/app_repository.dart';
import 'data/firebase_setup.dart';
import 'data/photo_store.dart';
import 'state/app_controller.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final docs = await getApplicationDocumentsDirectory();
  final overrides = useFirebase
      ? await firebaseOverrides(docs)
      : [
          appRepositoryProvider.overrideWithValue(
            LocalAppRepository(await SharedPreferences.getInstance()),
          ),
          photoStoreProvider.overrideWithValue(LocalPhotoStore(docs)),
        ];
  runApp(ProviderScope(overrides: overrides, child: const OdekakeApp()));
}
