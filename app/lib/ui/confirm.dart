import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

/// 消すなどの取り消せない操作の確認。消してよければ true。
Future<bool> confirmDelete(BuildContext context, String message) async {
  final l = context.l10n;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l.commonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l.commonConfirmDelete),
        ),
      ],
    ),
  );
  return ok ?? false;
}
