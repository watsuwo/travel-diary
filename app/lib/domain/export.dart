// ペア解除後の「自分の投稿を書き出す」の中身。docs/PRODUCT.md「プライバシーと別れた時の設計」:
// 30 日間は各自が自分の投稿を書き出せる。相手が作ったものは書き出さない。
import 'package:path/path.dart' as p;

import 'models.dart';

/// 書き出す JSON のファイル名。
const exportJsonName = 'odekake-techo.json';

class OwnPostsExport {
  const OwnPostsExport({required this.json, required this.photos});

  /// 書き出す JSON。思い出の photos は、書き出した写真のファイル名に置き換えてある。
  final Map<String, Object?> json;

  /// 書き出す写真のファイル名 → アプリのフォルダからの相対パス。
  final Map<String, String> photos;
}

/// 自分が作った行きたい場所・予定・思い出 (と思い出の写真) を書き出す形にする。
/// 行きたい場所のハートも、自分の分だけを残す (相手が何にハートしたかは相手の情報なので)。
/// 答え合わせの質問も、自分の答えだけ。[questionText] があれば質問の文を添える。
OwnPostsExport buildOwnPostsExport(
  AppData data,
  DateTime now, {
  String Function(String questionId)? questionText,
}) {
  final uid = data.uid;
  final photos = <String, String>{};
  final memories = <Map<String, Object?>>[];
  for (final m in data.memories) {
    if (m.createdBy != uid) continue;
    final names = <String>[];
    for (var i = 0; i < m.photos.length; i++) {
      final ext = p.extension(m.photos[i]);
      final name = '${m.id}-${i + 1}${ext.isEmpty ? '.jpg' : ext}';
      photos[name] = m.photos[i];
      names.add(name);
    }
    memories.add({...m.toJson(), 'photos': names});
  }
  return OwnPostsExport(
    json: {
      'app': 'odekake_techo',
      'exportVersion': 1,
      'exportedAt': now.toIso8601String(),
      'uid': uid,
      'name': data.pair?.names[uid],
      'places': [
        for (final pl in data.places)
          if (pl.addedBy == uid)
            {
              ...pl.toJson(),
              'hearts': [if (pl.hearts.contains(uid)) uid],
            },
      ],
      'plans': [
        for (final pn in data.plans)
          if (pn.createdBy == uid) pn.toJson(),
      ],
      'memories': memories,
      'answers': [
        for (final a in data.answers)
          if (a.uid == uid)
            {
              ...a.toJson(),
              if (questionText != null) 'question': questionText(a.questionId),
            },
      ],
      'specialDays': [
        for (final d in data.specialDays)
          if (d.createdBy == uid) d.toJson(),
      ],
    },
    photos: photos,
  );
}
