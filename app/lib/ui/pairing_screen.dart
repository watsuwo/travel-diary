import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import 'format.dart';

/// 01 ペアリング。自分の名前と付き合った日を入れて始める。相手を待たずに使い始められる。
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

  bool get _ready => _name.text.trim().isNotEmpty && _startedOn != null;

  Future<void> _pickDate() async {
    final now = ref.read(clockProvider)();
    final picked = await showDatePicker(
      context: context,
      initialDate: _startedOn ?? now,
      firstDate: DateTime(1950),
      lastDate: now,
      helpText: '付き合った日',
    );
    if (picked != null) setState(() => _startedOn = picked);
  }

  Future<void> _start() async {
    setState(() => _saving = true);
    await ref
        .read(appControllerProvider.notifier)
        .createPair(myName: _name.text.trim(), startedOn: _startedOn!);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 32),
            Text('おでかけ手帳', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text('ふたりの「行きたい」を予定に、予定を思い出に。', style: theme.textTheme.bodyLarge),
            const SizedBox(height: 40),
            TextField(
              key: const Key('pairing.name'),
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'あなたの呼び名',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('pairing.startedOn'),
              icon: const Icon(Icons.favorite_border),
              label: Text(
                _startedOn == null
                    ? '付き合った日を選ぶ'
                    : '付き合った日: ${formatDateWithYear(_startedOn!)}',
              ),
              onPressed: _pickDate,
            ),
            const SizedBox(height: 32),
            FilledButton(
              key: const Key('pairing.start'),
              onPressed: _ready && !_saving ? _start : null,
              child: const Text('はじめる'),
            ),
            const SizedBox(height: 16),
            Text(
              'はじめたあと、招待コードを相手に送ってください。相手が参加する前から、行きたい場所を貯められます。',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
