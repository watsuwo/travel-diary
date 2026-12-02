// 写真を選ぶ処理 (端末の写真ライブラリ)。テストで差し替える。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

/// 写真を選ぶ処理。テストで差し替える。
final photoPickerProvider = Provider<Future<List<String>> Function()>(
  (ref) => () async {
    final files = await ImagePicker().pickMultiImage(
      maxWidth: 2048,
      imageQuality: 85,
    );
    return [for (final f in files) f.path];
  },
);
