import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// 確認のダイアログの見出しを探す。見出しは終わりの言葉を折らないよう、見えない語結合子 (U+2060) を
/// 入れているので (lib/ui/confirm.dart の keepLastPhrase)、それを除いて比べる。
Finder findDialogTitle(String title) => find.byWidgetPredicate(
  (w) => w is Text && w.data?.replaceAll('\u2060', '') == title,
  description: 'dialog title "$title"',
);
