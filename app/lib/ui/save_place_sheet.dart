import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/place_previewer.dart';
import '../domain/models.dart';
import '../domain/place_preview.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'l10n.dart';
import 'map_pick_screen.dart';

/// 03 保存シート。共有元の URL・名前・タグ・ひとことメモで行きたい場所を保存する。
/// 新しく保存するとき、URL を入れると名前を読み取り、名前が空なら入れる (Firebase につないだ版だけ)。
/// 共有シートで届いた文は [sharedText] に渡す (URL を取り出して入れ、すぐ読み取る)。
/// [initialName] は名前の欄に入れておく文 (答え合わせの質問の、相手の答えなど)。
/// タグは、はじめは選ばない (決まったタグのまま保存されないように)。同じ名前か URL の場所がもうあれば、保存する前に聞く。
/// 書きかけで閉じようとしたら聞く。引いて閉じると確認を通らないので、閉じるのは右上のボタンと外側から。
Future<void> showSavePlaceSheet(
  BuildContext context, {
  Place? editing,
  String? sharedText,
  String? initialName,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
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
  late final _memo = TextEditingController(text: widget.editing?.memo);
  late PlaceTag? _tag = widget.editing?.tag;
  var _saving = false;

  /// 入れたものがあるか (あれば、閉じる前に聞く)。
  bool get _dirty {
    if (_saving) return false;
    final e = widget.editing;
    String t(TextEditingController c) => c.text.trim();
    if (e == null) {
      return _tag != null ||
          _location != null ||
          [_name, _url, _memo].any((c) => t(c).isNotEmpty);
    }
    return t(_name) != e.name ||
        _tag != e.tag ||
        t(_url) != e.url ||
        _location != e.location ||
        t(_memo) != e.memo;
  }

  /// 名前の読み取りの状態。
  Timer? _previewTimer;
  bool _previewing = false;
  bool _previewFailed = false;

  /// 最後に読み取りを始めた URL (同じ URL を何度も読まないように)。
  String? _previewedUrl;

  /// 地図の位置。URL から読み取れたら入れ、地図の画面で決め直せる。編集では今の位置から始める。
  late PlaceLocation? _location = widget.editing?.location;

  /// URL から読み取った位置を、そのまま使っているか (URL を変えたら外す。地図で決めたら外さない)。
  var _locationFromUrl = false;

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
    for (final c in [_name, _url, _memo]) {
      c.dispose();
    }
    super.dispose();
  }

  /// URL が変わったら、打ち終わるのを少し待ってから名前を読み取る。
  void _onUrlChanged(String text) {
    _previewTimer?.cancel();
    // 書きかけかどうかを見直す
    setState(() => _previewFailed = false);
    // 読み取った URL から変わったら、その URL の位置は使わない
    if (extractUrl(text) != _previewedUrl && _locationFromUrl) {
      _location = null;
      _locationFromUrl = false;
    }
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
      // 地図で決めた位置があれば、上書きしない
      if (!stale && (_location == null || _locationFromUrl)) {
        _location = result?.location;
        _locationFromUrl = _location != null;
      }
      _previewFailed = !stale && title == null;
      if (title != null && _name.text.trim().isEmpty) _name.text = title;
    });
  }

  Future<void> _save() async {
    final controller = ref.read(appControllerProvider.notifier);
    final editing = widget.editing;
    final tag = _tag!;
    if (editing == null) {
      final places = ref.read(appControllerProvider).value?.places ?? const [];
      final same = findSamePlace(places, name: _name.text, url: _url.text);
      if (same != null && !await _confirmDuplicate(same)) return;
      setState(() => _saving = true);
      await controller.addPlace(
        name: _name.text.trim(),
        tag: tag,
        url: _url.text.trim(),
        memo: _memo.text.trim(),
        location: _location,
      );
    } else {
      setState(() => _saving = true);
      await controller.updatePlace(
        editing.copyWith(
          name: _name.text.trim(),
          tag: tag,
          url: _url.text.trim(),
          memo: _memo.text.trim(),
          location: _location,
          clearLocation: _location == null,
        ),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  /// 同じ場所がもうあるとき、それでも保存するか聞く。保存するなら true。
  Future<bool> _confirmDuplicate(Place same) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.savePlaceDuplicateTitle),
        content: Text(l.savePlaceDuplicateBody(same.name)),
        actions: [
          TextButton(
            key: const Key('save.duplicate.cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.commonCancel),
          ),
          TextButton(
            key: const Key('save.duplicate.save'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.commonSave),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DiscardGuard(
      dirty: _dirty,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        // 欄はスクロールし、保存のボタンはキーボードのすぐ上に固定する (欄が隠れても押せるように)
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.editing == null
                                ? l.savePlaceNewTitle
                                : l.savePlaceEditTitle,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          key: const Key('save.close'),
                          tooltip: l.commonCloseTooltip,
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('save.name'),
                      controller: _name,
                      autofocus: widget.editing == null,
                      style: theme.textTheme.titleMedium,
                      textInputAction: TextInputAction.next,
                      decoration: _decoration(
                        scheme,
                        label: l.savePlaceNameLabel,
                        icon: Icons.place_outlined,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 20),
                    _Label(l.savePlaceTagLabel),
                    // 3 つのタグを、アイコン付きの同じ大きさの札で並べる。選んだものはテラコッタの地
                    Row(
                      children: [
                        for (final (i, t) in PlaceTag.values.indexed) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: _TagTile(
                              key: Key('save.tag.${t.name}'),
                              icon: placeTagIcon(t),
                              label: placeTagLabel(l, t),
                              selected: _tag == t,
                              onTap: () => setState(() => _tag = t),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (_tag == null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(2, 8, 2, 0),
                        child: Text(
                          l.savePlaceTagRequired,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    const SizedBox(height: 20),
                    TextField(
                      key: const Key('save.url'),
                      controller: _url,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.next,
                      onChanged: _onUrlChanged,
                      decoration:
                          _decoration(
                            scheme,
                            label: l.savePlaceUrlLabel,
                            icon: Icons.link,
                          ).copyWith(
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
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                    ),
                    const SizedBox(height: 10),
                    // 住所は手で入れず、地図で位置を決める (URL から読み取れたら入っている)
                    InkWell(
                      key: const Key('save.location'),
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        final name = _name.text.trim();
                        final result = await pickLocationOnMap(
                          context,
                          name: name.isEmpty
                              ? l.savePlaceLocationThisPlace
                              : name,
                          initial: _location,
                        );
                        if (result == null || !mounted) return;
                        setState(() {
                          _location = result.location;
                          _locationFromUrl = false;
                        });
                      },
                      child: InputDecorator(
                        decoration: _decoration(
                          scheme,
                          label: l.savePlaceLocationLabel,
                          icon: Icons.push_pin_outlined,
                        ).copyWith(suffixIcon: const Icon(Icons.chevron_right)),
                        child: Text(
                          _location == null
                              ? l.savePlaceLocationUnset
                              : l.savePlaceLocationSet,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: _location == null
                                ? scheme.onSurfaceVariant
                                : scheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _memo,
                      onChanged: (_) => setState(() {}),
                      minLines: 1,
                      maxLines: 3,
                      decoration: _decoration(
                        scheme,
                        label: l.savePlaceMemoLabel,
                        icon: Icons.edit_note,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('save.submit'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                textStyle: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: _name.text.trim().isEmpty || _tag == null || _saving
                  ? null
                  : _save,
              child: Text(l.commonSave),
            ),
          ],
        ),
      ),
    );
  }

  /// 入力欄の形 (地・線・角はテーマ)。左に何の欄かのアイコンを置く。
  static InputDecoration _decoration(
    ColorScheme scheme, {
    required String label,
    required IconData icon,
  }) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon, color: scheme.onSurfaceVariant),
  );
}

/// 小さな見出し。
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// タグの札。アイコンと名前を縦に並べ、選んでいるかも読み上げる。
class _TagTile extends StatelessWidget {
  const _TagTile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fg = selected ? scheme.onPrimary : scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? scheme.primary : scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              children: [
                Icon(icon, color: selected ? fg : scheme.primary),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: fg,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
