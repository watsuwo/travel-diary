import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

/// 入れなくてもよい欄のラベル。ラベルの横に、小さな灰色の「任意」を付ける (docs/DESIGN.md「入力欄」)。
Widget optionalLabel(BuildContext context, String label) {
  final scheme = Theme.of(context).colorScheme;
  return Text.rich(
    TextSpan(
      text: label,
      children: [
        TextSpan(
          text: '  ${context.l10n.commonOptional}',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}
