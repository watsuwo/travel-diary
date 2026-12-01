// 行きたい場所と思い出の一覧の、検索欄・絞り込みの札・下からのシート
// (docs/DESIGN.md「04 行きたい: 探す・絞り込む・並べ替える」)。
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

/// 一覧の上の検索欄。入れるたびに [onChanged] を呼ぶ (決定のボタンは置かない)。
class ListSearchField extends StatelessWidget {
  const ListSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: ValueListenableBuilder(
        valueListenable: controller,
        builder: (context, value, _) => TextField(
          key: const Key('list.search'),
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: const Icon(Icons.search),
            isDense: true,
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    key: const Key('list.search.clear'),
                    tooltip: l.searchClearTooltip,
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

/// 押すと下からシートを出す札。条件をかけているとき ([active]) は色を付け、名前を中身に替える。
class FilterSheetChip extends StatelessWidget {
  const FilterSheetChip({
    super.key,
    required this.label,
    required this.active,
    required this.onPressed,
    this.icon,
    this.semanticLabel,
  });

  final String label;
  final bool active;
  final VoidCallback onPressed;
  final IconData? icon;

  /// 読み上げの名前 (「タグ、ご飯ほか1」のように、何の札かも読む)。
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        label: semanticLabel,
        excludeSemantics: semanticLabel != null,
        button: true,
        selected: active,
        child: FilterChip(
          avatar: icon == null ? null : Icon(icon, size: 18),
          showCheckmark: false,
          selected: active,
          label: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label),
              const SizedBox(width: 2),
              const Icon(Icons.arrow_drop_down, size: 18),
            ],
          ),
          onSelected: (_) => onPressed(),
        ),
      ),
    );
  }
}

/// かけている条件と件数 (「「パン」・ご飯で 4件」) と「条件を外す」。
class FilterSummary extends StatelessWidget {
  const FilterSummary({
    super.key,
    required this.conditions,
    required this.count,
    required this.onClear,
  });

  final List<String> conditions;
  final int count;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l.filterSummary(conditions.join(l.listSeparator), count),
              key: const Key('list.filterSummary'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton(
            key: const Key('list.filterClear'),
            onPressed: onClear,
            child: Text(l.filterClear),
          ),
        ],
      ),
    );
  }
}

/// 条件に合うものがないとき。条件を外すボタンを添える (行き止まりにしない)。
class NoMatch extends StatelessWidget {
  const NoMatch({super.key, required this.message, required this.onClear});

  final String message;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            key: const Key('list.noMatch'),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: onClear, child: Text(context.l10n.filterClear)),
        ],
      ),
    ),
  );
}

/// 選んだ名前を札に出す形にする (1 つならその名前、2 つ以上なら「ご飯ほか1」)。
String chipValue(BuildContext context, List<String> names) => switch (names) {
  [final only] => only,
  [final first, ...final rest] => context.l10n.filterChipMore(
    first,
    rest.length,
  ),
  [] => '',
};

/// 1 つだけ選ぶシート (並べ替え)。選んだら閉じて返す。やめたら null。
Future<T?> showSingleChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<({T value, String label})> options,
  required T selected,
}) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  builder: (context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetTitle(title),
        RadioGroup<T>(
          groupValue: selected,
          onChanged: (v) => Navigator.of(context).pop(v),
          child: Column(
            children: [
              for (final (i, o) in options.indexed)
                RadioListTile<T>(
                  key: Key('sheet.option.$i'),
                  value: o.value,
                  title: Text(o.label),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    ),
  ),
);

/// いくつでも選べるシートの 1 行。[parent] を選んでいると、この行は選んだことになり、押せない
/// (都道府県ごと選んだときの市区町村)。
class SheetOption<T> {
  const SheetOption({
    required this.value,
    required this.label,
    this.count,
    this.parent,
  });

  final T value;
  final String label;
  final int? count;
  final T? parent;
}

/// いくつでも選べるシート (タグ・地域・保存した人)。「外す」でこのシートの選択を空にし、
/// 「{n}件を見る」で決める ([countFor] は、その選択にしたときの件数)。やめたら null。
Future<Set<T>?> showMultiChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<SheetOption<T>> options,
  required Set<T> selected,
  required int Function(Set<T>) countFor,
}) => showModalBottomSheet<Set<T>>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (context) {
    var chosen = {...selected};
    return StatefulBuilder(
      builder: (context, setState) {
        final l = context.l10n;
        final scheme = Theme.of(context).colorScheme;
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SheetTitle(title),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final (i, o) in options.indexed)
                        Builder(
                          builder: (context) {
                            final implied =
                                o.parent != null && chosen.contains(o.parent);
                            return CheckboxListTile(
                              key: Key('sheet.option.$i'),
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.only(
                                left: o.parent == null ? 16 : 48,
                                right: 16,
                              ),
                              value: implied || chosen.contains(o.value),
                              onChanged: implied
                                  ? null
                                  : (on) => setState(() {
                                      if (on ?? false) {
                                        chosen.add(o.value);
                                        // 親を選んだら、その下の行の選択は親にまとめる
                                        chosen.removeAll([
                                          for (final c in options)
                                            if (c.parent == o.value) c.value,
                                        ]);
                                      } else {
                                        chosen.remove(o.value);
                                      }
                                    }),
                              title: Text(o.label),
                              secondary: o.count == null
                                  ? null
                                  : Text(
                                      '${o.count}',
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('sheet.clear'),
                          onPressed: chosen.isEmpty
                              ? null
                              : () => setState(() => chosen = {}),
                          child: Text(l.filterSheetClear),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          key: const Key('sheet.apply'),
                          onPressed: () => Navigator.of(context).pop(chosen),
                          child: Text(l.filterSheetShow(countFor(chosen))),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  },
);

class _SheetTitle extends StatelessWidget {
  const _SheetTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}
