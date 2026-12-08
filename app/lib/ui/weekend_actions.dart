import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/weekend_service.dart';
import '../domain/weekend.dart';
import 'l10n.dart';

/// 「この案で行く」。押すと案の日にふたりの予定を入れ、「予定に入れました」と知らせてホームに戻る
/// (docs/DESIGN.md の「12 週末の案」)。ホームのカードからも、案を見ずに押せる。
class AcceptSuggestionButton extends ConsumerStatefulWidget {
  const AcceptSuggestionButton({
    super.key,
    required this.suggestion,
    this.expand = false,
  });

  final WeekendSuggestion suggestion;

  /// 横いっぱいに広げる (12 週末の案の下に固定するとき)。
  final bool expand;

  @override
  ConsumerState<AcceptSuggestionButton> createState() =>
      _AcceptSuggestionButtonState();
}

class _AcceptSuggestionButtonState
    extends ConsumerState<AcceptSuggestionButton> {
  var _busy = false;

  Future<void> _accept() async {
    final service = ref.read(weekendServiceProvider);
    if (service == null) return;
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await service.accept(weekId: widget.suggestion.weekId);
      messenger.showSnackBar(SnackBar(content: Text(l.weekendAccepted)));
      navigator.popUntil((r) => r.isFirst);
    } on WeekendException catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.error == WeekendError.notAllowed
                ? l.weekendAcceptNotAllowed
                : l.weekendAcceptFailed,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FilledButton(
    key: const Key('weekend.accept'),
    style: FilledButton.styleFrom(
      minimumSize: widget.expand
          ? const Size.fromHeight(52)
          : const Size(0, 44),
    ),
    onPressed: _busy ? null : _accept,
    child: Text(context.l10n.weekendAccept),
  );
}

/// 「別の案を見る」のシート。理由は選ばなくても押せる。押すと次の案に変わり、相手の画面の案も変わる。
Future<void> showSkipSheet(BuildContext context, WeekendSuggestion s) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => _SkipSheet(suggestion: s),
    );

class _SkipSheet extends ConsumerStatefulWidget {
  const _SkipSheet({required this.suggestion});

  final WeekendSuggestion suggestion;

  @override
  ConsumerState<_SkipSheet> createState() => _SkipSheetState();
}

class _SkipSheetState extends ConsumerState<_SkipSheet> {
  SkipReason? _reason;
  var _busy = false;

  static String _label(AppLocalizations l, SkipReason r) => switch (r) {
    SkipReason.far => l.weekendSkipFar,
    SkipReason.notInMood => l.weekendSkipNotInMood,
    SkipReason.beenThere => l.weekendSkipBeenThere,
  };

  Future<void> _skip() async {
    final service = ref.read(weekendServiceProvider);
    if (service == null) return;
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    String? message;
    try {
      final outcome = await service.skip(
        weekId: widget.suggestion.weekId,
        reason: _reason,
      );
      message = switch (outcome) {
        SkipOutcome.changed || SkipOutcome.unchanged => null,
        SkipOutcome.noCandidates => l.weekendSkipNoCandidates,
        SkipOutcome.limitReached => l.weekendSkipLimit,
      };
    } on WeekendException {
      message = l.weekendSkipFailed;
    }
    navigator.pop();
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final canSkip = widget.suggestion.canSkip;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l.weekendSkipReasonTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l.weekendSkipReasonHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in SkipReason.values)
                  ChoiceChip(
                    key: Key('skip.reason.${r.name}'),
                    label: Text(_label(l, r)),
                    selected: _reason == r,
                    // もう一度押すと、選ばないに戻る
                    onSelected: canSkip
                        ? (on) => setState(() => _reason = on ? r : null)
                        : null,
                  ),
              ],
            ),
            if (!canSkip) ...[
              const SizedBox(height: 12),
              Text(l.weekendSkipLimit, key: const Key('skip.limit')),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('skip.confirm'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: canSkip && !_busy ? _skip : null,
              child: Text(l.weekendSkip),
            ),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurfaceVariant,
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l.commonCancel),
            ),
          ],
        ),
      ),
    );
  }
}
