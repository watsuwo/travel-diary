// 共有された URL から読み取った、行きたい場所の名前の候補 (Cloud Functions の fetchPlacePreview が返すもの)。
import 'models.dart';

/// URL から読み取ったもの。読めなかった項目は null。
class const PlacePreview({
  /// 場所の名前の候補。サイト名だけの題名 (ログインしないと見えないページ) は入らない。
  final String? title,

  /// サイトの名前 (食べログ・Google Maps など)。
  final String? siteName,

  /// 場所の緯度経度 (Google マップの URL・ページに書かれていれば)。
  final PlaceLocation? location,
}) {
  factory fromJson(Map<Object?, Object?> json) => PlacePreview(
    title: _nonEmpty(json['title']),
    siteName: _nonEmpty(json['siteName']),
    location: switch (json['location']) {
      final Map<Object?, Object?> loc => PlaceLocation.tryParse(
        loc['lat'],
        loc['lng'],
      ),
      _ => null,
    },
  );

  static String? _nonEmpty(Object? v) =>
      v is String && v.trim().isNotEmpty ? v.trim() : null;
}

final _urlPattern = RegExp(r'''https?://[^\s<>"'「」]+''', caseSensitive: false);

/// 文の中の最初の http(s) の URL。共有シートからは「説明文 + URL」の形で届くことが多いので、URL だけを取り出す。
/// 末尾の句読点・閉じかっこは URL に含めない。なければ null。
String? extractUrl(String text) {
  final m = _urlPattern.firstMatch(text);
  if (m == null) return null;
  var url = m.group(0)!;
  while (url.isNotEmpty && '.,;:!?)]}、。）'.contains(url[url.length - 1])) {
    // (…) を含む URL (Wikipedia など) の閉じかっこは残す
    if (url.endsWith(')') &&
        '('.allMatches(url).length >= ')'.allMatches(url).length) {
      break;
    }
    url = url.substring(0, url.length - 1);
  }
  final uri = Uri.tryParse(url);
  return uri != null && uri.host.isNotEmpty ? url : null;
}

/// 行きたい場所の保存元 (url) として開いてよい URL。http・https で、ホストがあるものだけ。
/// 相手が書いた値でもあるので、ほかのアプリを動かす URL (intent:・tel:・独自のスキーム) や
/// javascript:・file: は開かない (docs/security.md)。開けなければ null。
Uri? webUrl(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null || uri.host.isEmpty) return null;
  return uri.scheme == 'http' || uri.scheme == 'https' ? uri : null;
}
