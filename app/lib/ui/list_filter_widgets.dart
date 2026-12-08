// 行きたい場所と思い出の一覧の、検索欄・絞り込みの札・下からのシート
// (docs/DESIGN.md「04 行きたい: 探す・絞り込む・並べ替える」)。
import 'package:material_ui/material_ui.dart';

import '../domain/list_filters.dart';
import '../domain/models.dart';
import 'l10n.dart';
import 'theme.dart';

/// 画面の言葉 (タグの名前) まで含めて、場所が条件に合うかを見る。
extension PlaceFilterOnScreen on PlaceFilter {
  bool Function(Place) matcher(BuildContext context) {
    final l = context.l10n;
    return (p) =>
        matches(p, tagLabel: p.tag == null ? null : placeTagLabel(l, p.tag!));
  }
}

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

/// 一覧の上の切り替えの 1 つ分。[count] があれば、名前のあとに小さく添える。
typedef ListTabItem<T> = ({T value, String label, int? count, Key? key});

/// 文字を大きくしている (この倍率より大きい) か。並びを 1 行に詰めず、行を分けるかを決める。
bool largeText(BuildContext context, [double above = 1.15]) =>
    MediaQuery.textScalerOf(context).scale(1) > above;

/// 一覧の上の、切り替え ([tabs]) と並べ替え ([sort]) の行。ふだんは 1 行に並べ、
/// 文字を大きくしているときは、切り替えが切れないよう並べ替えを次の行の右に回す。
class TabsWithSort extends StatelessWidget {
  const TabsWithSort({super.key, required this.tabs, this.sort});

  final Widget tabs;
  final Widget? sort;

  @override
  Widget build(BuildContext context) {
    final sort = this.sort;
    // 並べ替えのない画面 (地図) でも、切り替えは左に寄せる。真ん中に置くと、
    // 一覧と地図を行き来するたびに切り替えの位置が動き、押す所がずれる
    if (sort == null) {
      return Align(alignment: AlignmentDirectional.centerStart, child: tabs);
    }
    if (largeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tabs,
          Align(alignment: AlignmentDirectional.centerEnd, child: sort),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: tabs),
        const SizedBox(width: 8),
        sort,
      ],
    );
  }
}

/// 一覧の上の切り替え (行きたい: 行きたい・行った・すべて / 思い出: タイムライン・アルバム・地図)。
/// 枠で囲まず、選んでいるものを太く藍にして、下に藍の線を引く (改札の表示のように)。数は数字の書体で添える。
/// 幅が足りないときは横に流せる。
class ListTabs<T> extends StatelessWidget {
  const ListTabs({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
  });

  final List<ListTabItem<T>> items;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final item in items)
          _ListTab(
            key: item.key,
            label: item.label,
            count: item.count,
            selected: item.value == selected,
            onTap: () => onChanged(item.value),
          ),
      ],
    ),
  );
}

class _ListTab extends StatelessWidget {
  const _ListTab({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final color = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: count == null ? label : l.listTabLabel(label, count!),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            // 下線を、文字の幅にそろえる
            child: IntrinsicWidth(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        label,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: color,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      if (count != null) ...[
                        const SizedBox(width: 4),
                        Text(
                          '$count',
                          style: AppTheme.numerals(
                            17,
                            color: color,
                            weight: selected
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  // 選んでいるものだけ、下に藍の線
                  ColoredBox(
                    color: selected ? color : Colors.transparent,
                    child: const SizedBox(height: 3),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 並べ替えの札。今の並びを文字で見せ、押すと選ぶシートを開く。
class SortChip extends StatelessWidget {
  const SortChip({
    super.key,
    required this.label,
    required this.tooltip,
    required this.onPressed,
  });

  final String label;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ActionChip(
    avatar: const Icon(Icons.swap_vert, size: 18),
    label: Text(label),
    tooltip: tooltip,
    onPressed: onPressed,
    visualDensity: VisualDensity.compact,
  );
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
