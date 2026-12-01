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
    this.trailing,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          Expanded(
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
          ),
          if (trailing case final action?) ...[
            const SizedBox(width: 8),
            action,
          ],
        ],
      ),
    );
  }
}

/// 条件に合うものがないとき。条件を外すボタンを添える (行き止まりにしない)。
class NoMatch extends StatelessWidget {
  const NoMatch({
    super.key,
    required this.message,
    required this.onClear,
    this.actionLabel,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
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
          TextButton(
            key: const Key('list.filterClear'),
            onPressed: onClear,
            child: Text(actionLabel ?? context.l10n.filterClear),
          ),
        ],
      ),
    ),
  );
}

/// 1 つだけ選ぶシート (並べ替え)。選んだら閉じて返す。やめたら null。
Future<T?> showSingleChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<({T value, String label})> options,
  required T selected,
}) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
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
  ),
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
