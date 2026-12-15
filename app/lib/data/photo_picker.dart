// 写真を選ぶ処理 (端末の写真ライブラリ)。テストで差し替える。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

/// 写真を選ぶ処理。[limit] があれば、その枚数まで (1 以上)。テストで差し替える。
/// Android の古い選ぶ画面は上限を守らないことがあるので、呼ぶ側でも切り詰める。
typedef PhotoPicker = Future<List<String>> Function({int? limit});

final photoPickerProvider = Provider<PhotoPicker>(
  (ref) => ({int? limit}) async {
    final files = await ImagePicker().pickMultiImage(
      maxWidth: 2048,
      imageQuality: 85,
      limit: limit,
    );
    return [for (final f in files) f.path];
  },
);
