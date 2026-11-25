import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import 'l10n.dart';

/// 03 保存シート。共有元の URL・名前・タグ・ひとことメモで行きたい場所を保存する。
/// 共有シート (Instagram などからの共有) と URL からの名前の読み取り (OGP) は、ネイティブの拡張と Cloud Functions ができてから。
Future<void> showSavePlaceSheet(BuildContext context, {Place? editing}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => SavePlaceSheet(editing: editing),
  );
}

class SavePlaceSheet extends ConsumerStatefulWidget {
  const SavePlaceSheet({super.key, this.editing});

  /// 編集するときの元の場所。null なら新しく保存する。
  final Place? editing;

  @override
  ConsumerState<SavePlaceSheet> createState() => _SavePlaceSheetState();
}

class _SavePlaceSheetState extends ConsumerState<SavePlaceSheet> {
  late final _name = TextEditingController(text: widget.editing?.name);
  late final _url = TextEditingController(text: widget.editing?.url);
  late final _address = TextEditingController(text: widget.editing?.address);
  late final _memo = TextEditingController(text: widget.editing?.memo);
  late var _tag = widget.editing?.tag ?? PlaceTag.food;

  @override
  void dispose() {
    for (final c in [_name, _url, _address, _memo]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final controller = ref.read(appControllerProvider.notifier);
    final editing = widget.editing;
    if (editing == null) {
      await controller.addPlace(
        name: _name.text.trim(),
        tag: _tag,
        url: _url.text.trim(),
        address: _address.text.trim(),
        memo: _memo.text.trim(),
      );
    } else {
      await controller.updatePlace(
        editing.copyWith(
          name: _name.text.trim(),
          tag: _tag,
          url: _url.text.trim(),
          address: _address.text.trim(),
          memo: _memo.text.trim(),
        ),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.editing == null
                  ? l.savePlaceNewTitle
                  : l.savePlaceEditTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('save.name'),
              controller: _name,
              autofocus: widget.editing == null,
              decoration: InputDecoration(labelText: l.savePlaceNameLabel),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final t in PlaceTag.values)
                  ChoiceChip(
                    label: Text(placeTagLabel(l, t)),
                    selected: _tag == t,
                    onSelected: (_) => setState(() => _tag = t),
                  ),
              ],
            ),
            TextField(
              controller: _url,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(labelText: l.savePlaceUrlLabel),
            ),
            TextField(
              controller: _address,
              decoration: InputDecoration(labelText: l.savePlaceAddressLabel),
            ),
            TextField(
              controller: _memo,
              decoration: InputDecoration(labelText: l.savePlaceMemoLabel),
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('save.submit'),
              onPressed: _name.text.trim().isEmpty ? null : _save,
              child: Text(l.commonSave),
            ),
          ],
        ),
      ),
    );
  }
}
