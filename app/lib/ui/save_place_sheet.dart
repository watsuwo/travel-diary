import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/place_previewer.dart';
import '../domain/models.dart';
import '../domain/place_preview.dart';
import '../state/app_controller.dart';
import 'l10n.dart';

/// 03 保存シート。共有元の URL・名前・タグ・ひとことメモで行きたい場所を保存する。
/// 新しく保存するとき、URL を入れると名前を読み取り、名前が空なら入れる (Firebase につないだ版だけ)。
/// 共有シートで届いた文は [sharedText] に渡す (URL を取り出して入れ、すぐ読み取る)。
/// [initialName] は名前の欄に入れておく文 (答え合わせの質問の、相手の答えなど)。
Future<void> showSavePlaceSheet(
  BuildContext context, {
  Place? editing,
  String? sharedText,
  String? initialName,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => SavePlaceSheet(
      editing: editing,
      sharedText: sharedText,
      initialName: initialName,
    ),
  );
}

class SavePlaceSheet extends ConsumerStatefulWidget {
  const SavePlaceSheet({
    super.key,
    this.editing,
    this.sharedText,
    this.initialName,
  });

  /// 編集するときの元の場所。null なら新しく保存する。
  final Place? editing;

  /// 共有シートで届いた文 (「説明文 + URL」など)。URL があれば URL の欄に入れて名前を読み取り、
  /// なければメモに入れる。
  final String? sharedText;

  /// 名前の欄に入れておく文。編集するときは使わない。
  final String? initialName;

  @override
  ConsumerState<SavePlaceSheet> createState() => _SavePlaceSheetState();
}

class _SavePlaceSheetState extends ConsumerState<SavePlaceSheet> {
  late final _name = TextEditingController(
    text: widget.editing?.name ?? widget.initialName,
  );
  late final _url = TextEditingController(text: widget.editing?.url);
  late final _address = TextEditingController(text: widget.editing?.address);
  late final _memo = TextEditingController(text: widget.editing?.memo);
  late var _tag = widget.editing?.tag ?? PlaceTag.food;

  /// 名前の読み取りの状態。
  Timer? _previewTimer;
  bool _previewing = false;
  bool _previewFailed = false;

  /// 最後に読み取りを始めた URL (同じ URL を何度も読まないように)。
  String? _previewedUrl;

  /// URL から読み取った位置。新しく保存するときに使う (編集では位置は地図の画面で変える)。
  PlaceLocation? _location;

  @override
  void initState() {
    super.initState();
    final shared = widget.sharedText?.trim();
    if (widget.editing != null || shared == null || shared.isEmpty) return;
    final url = extractUrl(shared);
    if (url == null) {
      _memo.text = shared;
      return;
    }
    _url.text = url;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _preview(url);
    });
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    for (final c in [_name, _url, _address, _memo]) {
      c.dispose();
    }
    super.dispose();
  }

  /// URL が変わったら、打ち終わるのを少し待ってから名前を読み取る。
  void _onUrlChanged(String text) {
    _previewTimer?.cancel();
    if (_previewFailed) setState(() => _previewFailed = false);
    // 読み取った URL から変わったら、その URL の位置は使わない
    if (extractUrl(text) != _previewedUrl) _location = null;
    _previewTimer = Timer(
      const Duration(milliseconds: 600),
      () => _preview(text),
    );
  }

  /// 編集中でなく、名前が空で、読み取れる版のときだけ読む。結果は、名前がまだ空のときだけ入れる (打った名前は消さない)。
  /// 説明文ごと貼られたら、URL の欄は URL だけにする。
  Future<void> _preview(String text) async {
    final previewer = ref.read(placePreviewerProvider);
    final url = extractUrl(text);
    if (previewer == null ||
        widget.editing != null ||
        url == null ||
        url == _previewedUrl ||
        _name.text.trim().isNotEmpty) {
      return;
    }
    _previewedUrl = url;
    if (text.trim() != url) _url.text = url;
    setState(() => _previewing = true);
    PlacePreview? result;
    try {
      result = await previewer(url);
    } on Exception {
      result = null;
    }
    if (!mounted) return;
    // 読んでいる間に URL を書き換えられたら、結果は使わない
    final stale = _url.text.trim() != url;
    final title = stale ? null : result?.title;
    setState(() {
      _previewing = false;
      if (!stale) _location = result?.location;
      _previewFailed = !stale && title == null;
      if (title != null && _name.text.trim().isEmpty) _name.text = title;
    });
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
        location: _location,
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
              key: const Key('save.url'),
              controller: _url,
              keyboardType: TextInputType.url,
              onChanged: _onUrlChanged,
              decoration: InputDecoration(
                labelText: l.savePlaceUrlLabel,
                helperText: _previewing
                    ? l.savePlaceReadingUrl
                    : _previewFailed
                    ? l.savePlaceReadUrlFailed
                    : null,
                suffixIcon: _previewing
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : null,
              ),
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
