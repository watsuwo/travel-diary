// URL から行きたい場所の名前を読み取る。外部サイトへのアクセスは Cloud Functions (fetchPlacePreview) が行い、
// アプリはその関数を呼ぶだけにする (docs/PRODUCT.md「システム構成」)。
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/place_preview.dart';

/// URL を渡すと、読み取った名前の候補を返す。読めなかったら例外。
typedef PlacePreviewer = Future<PlacePreview> Function(String url);

/// 読み取りの手段。サーバーにつないでいない版では null (読み取らない)。
/// Firebase につないだ版は firebase_setup.dart で差し替える。テストでも差し替える。
final placePreviewerProvider = Provider<PlacePreviewer?>((ref) => null);
