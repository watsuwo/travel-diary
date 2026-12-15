import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

/// 「⋯」の中に、「編集」の上に足す項目。
typedef MoreMenuItem = ({Key key, String label, VoidCallback onTap});

/// 詳細の見出しや編集のシートの右上に置く「⋯」。中に「編集」と「削除」(赤) を並べる。
/// 思い出・行きたい場所・予定でそろえる (docs/DESIGN.md「形」の編集と削除)。
/// Key は `<keyPrefix>.more`・`.edit`・`.delete`。[onEdit] がなければ「削除」だけ。
/// [items] は「編集」の上に並べる (思い出の「写真をすべて保存」など)。
class MoreMenu extends StatelessWidget {
  const MoreMenu({
    super.key,
    required this.keyPrefix,
    this.onEdit,
    required this.onDelete,
    this.items = const [],
  });

  final String keyPrefix;
  final VoidCallback? onEdit;
  final VoidCallback onDelete;
  final List<MoreMenuItem> items;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return PopupMenuButton<VoidCallback>(
      key: Key('$keyPrefix.more'),
      icon: const Icon(Icons.more_horiz),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        for (final item in items)
          PopupMenuItem(
            key: item.key,
            value: item.onTap,
            child: Text(item.label),
          ),
        if (onEdit case final edit?)
          PopupMenuItem(
            key: Key('$keyPrefix.edit'),
            value: edit,
            child: Text(l.commonEditTooltip),
          ),
        PopupMenuItem(
          key: Key('$keyPrefix.delete'),
          value: onDelete,
          child: Text(
            l.commonDeleteTooltip,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    );
  }
}
