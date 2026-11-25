import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import '../data/app_repository.dart';
import '../state/app_controller.dart';
import 'account_screen.dart';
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
    final l = context.l10n;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 32),
            Text(l.appTitle, style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(l.appTagline, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 40),
            TextField(
              key: const Key('pairing.name'),
              controller: _name,
              decoration: InputDecoration(
                labelText: l.pairingNameLabel,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('pairing.startedOn'),
              icon: const Icon(Icons.favorite_border),
              label: Text(
                _startedOn == null
                    ? l.pairingPickStartedOn
                    : l.pairingStartedOn(formatDateWithYear(l, _startedOn!)),
              ),
              onPressed: _pickDate,
            ),
            const SizedBox(height: 32),
            FilledButton(
              key: const Key('pairing.start'),
              onPressed: _ready && !_saving ? _start : null,
              child: Text(l.pairingStart),
            ),
            const SizedBox(height: 16),
            Text(l.pairingStartHint, style: theme.textTheme.bodySmall),
            const SizedBox(height: 32),
            const Divider(),
            const SizedBox(height: 16),
            Text(l.pairingJoinHint, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('pairing.join'),
              icon: const Icon(Icons.group_add_outlined),
              label: Text(l.pairingJoin),
              onPressed: _hasName && !_saving ? _join : null,
            ),
            // 入れ直した・機種を変えたときに、つないでおいたアカウントでデータに戻る (Firebase につないだ版だけ)
            if (ref.watch(accountServiceProvider) != null) ...[
              const SizedBox(height: 32),
              const Divider(),
              const SizedBox(height: 16),
              const RestoreAccountButtons(),
            ],
          ],
        ),
      ),
    );
  }
}
