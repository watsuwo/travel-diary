import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import '../data/app_repository.dart';
import '../state/app_controller.dart';
import 'account_screen.dart';
import 'app_mark.dart';
import 'format.dart';
import 'l10n.dart';
import 'text_input_dialog.dart';

/// 01 ペアリング。自分の名前と付き合った日を入れて始める。相手を待たずに使い始められる。
/// 相手から招待コードが届いていれば、呼び名を入れてコードで参加する。
class PairingScreen extends ConsumerStatefulWidget {
  const PairingScreen({super.key});

  @override
  ConsumerState<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends ConsumerState<PairingScreen> {
  final _name = TextEditingController();
  DateTime? _startedOn;
  var _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _hasName => _name.text.trim().isNotEmpty;

  bool get _ready => _hasName && _startedOn != null;

  Future<void> _pickDate() async {
    final now = ref.read(clockProvider)();
    final picked = await showDatePicker(
      context: context,
      initialDate: _startedOn ?? now,
      firstDate: DateTime(1950),
      lastDate: now,
      helpText: context.l10n.pairingStartedOnHelp,
    );
    if (picked != null) setState(() => _startedOn = picked);
  }

  Future<void> _start() async {
    setState(() => _saving = true);
    await ref
        .read(appControllerProvider.notifier)
        .createPair(myName: _name.text.trim(), startedOn: _startedOn!);
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _join() async {
    final controller = ref.read(appControllerProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    if (!controller.canJoinByCode) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(pairJoinErrorMessage(l, PairJoinError.serverRequired)),
        ),
      );
      return;
    }
    final code = await showTextInputDialog(
      context,
      title: l.pairingJoinDialogTitle,
      label: l.pairingCodeLabel,
      submitLabel: l.pairingJoinSubmit,
      fieldKey: const Key('pairing.code'),
      submitKey: const Key('pairing.code.submit'),
    );
    if (code == null || code.isEmpty || !mounted) return;
    setState(() => _saving = true);
    try {
      await controller.joinPair(code: code, myName: _name.text.trim());
    } on PairJoinException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(pairJoinErrorMessage(l, e.error))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l = context.l10n;
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const _Welcome(),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Step(number: 1, label: l.pairingNameLabel),
                  TextField(
                    key: const Key('pairing.name'),
                    controller: _name,
                    textInputAction: TextInputAction.done,
                    decoration: _fieldDecoration(scheme),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 24),
                  _Step(number: 2, label: l.pairingStartedOnHelp),
                  // 日付は押して選ぶ。入力欄と同じ形にして、押せることが分かるようにする
                  InkWell(
                    key: const Key('pairing.startedOn'),
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(14),
                    child: InputDecorator(
                      decoration: _fieldDecoration(scheme).copyWith(
                        suffixIcon: Icon(
                          Icons.calendar_month_outlined,
                          color: scheme.primary,
                        ),
                      ),
                      child: Text(
                        _startedOn == null
                            ? l.pairingPickStartedOn
                            : formatDateWithYear(l, _startedOn!),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: _startedOn == null
                              ? scheme.onSurfaceVariant
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  FilledButton(
                    key: const Key('pairing.start'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      textStyle: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: _ready && !_saving ? _start : null,
                    child: Text(l.pairingStart),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l.pairingStartHint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 32),
                  // 相手から招待コードが届いた人は、こちら
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l.pairingJoinHint,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          key: const Key('pairing.join'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            backgroundColor: scheme.surface,
                          ),
                          icon: const Icon(Icons.group_add_outlined),
                          label: Text(l.pairingJoin),
                          onPressed: _hasName && !_saving ? _join : null,
                        ),
                      ],
                    ),
                  ),
                  // 入れ直した・機種を変えたときに、つないでおいたアカウントでデータに戻る (Firebase につないだ版だけ)
                  if (ref.watch(accountServiceProvider) != null) ...[
                    const SizedBox(height: 24),
                    const RestoreAccountButtons(),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static InputDecoration _fieldDecoration(ColorScheme scheme) =>
      InputDecoration(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      );
}

/// はじめに出す面。アイコンと同じテラコッタの地に、てくてくの印・アプリの名前・ひとこと。
class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    final on = theme.colorScheme.onPrimary;
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.primary,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ExcludeSemantics(child: AppMark(size: 72, framed: true)),
              const SizedBox(height: 20),
              Semantics(
                header: true,
                child: Text(
                  l.appTitle,
                  style: theme.textTheme.headlineLarge?.copyWith(
                    color: on,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l.appTagline,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: on.withValues(alpha: 0.9),
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 入れる順の番号と見出し (1 呼び名 → 2 付き合った日)。
class _Step extends StatelessWidget {
  const _Step({required this.number, required this.label});

  final int number;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '$number',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
