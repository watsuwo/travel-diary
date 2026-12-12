import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

enum _MoreAction { edit, delete }

/// 詳細の見出しや編集のシートの右上に置く「⋯」。中に「編集」と「削除」(赤) を並べる。
/// 思い出・行きたい場所・予定でそろえる (docs/DESIGN.md「形」の編集と削除)。
/// Key は `<keyPrefix>.more`・`.edit`・`.delete`。[onEdit] がなければ「削除」だけ。
class MoreMenu extends StatelessWidget {
  const MoreMenu({
    super.key,
    required this.keyPrefix,
    this.onEdit,
    required this.onDelete,
  });

  final String keyPrefix;
  final VoidCallback? onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return PopupMenuButton<_MoreAction>(
      key: Key('$keyPrefix.more'),
      icon: const Icon(Icons.more_horiz),
      onSelected: (action) => switch (action) {
        _MoreAction.edit => onEdit?.call(),
        _MoreAction.delete => onDelete(),
      },
      itemBuilder: (_) => [
        if (onEdit != null)
          PopupMenuItem(
            key: Key('$keyPrefix.edit'),
            value: _MoreAction.edit,
            child: Text(l.commonEditTooltip),
          ),
        PopupMenuItem(
          key: Key('$keyPrefix.delete'),
          value: _MoreAction.delete,
          child: Text(
            l.commonDeleteTooltip,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    );
  }
}
