import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/photo_key.dart';
import '../state/app_controller.dart';
import 'l10n.dart';
import 'app_mark.dart';

/// 写真の鍵。写真は端末で暗号化してから上げるので、鍵がないと、相手の写真は開けず、自分の写真も相手に届かない。
/// 鍵があれば見せてコピーでき、なければ (機種変更のあとなど) 入力して保存する。
/// 作りは docs/DESIGN.md の「写真の鍵」。
class PhotoKeyScreen extends ConsumerStatefulWidget {
  const PhotoKeyScreen({super.key});

  @override
  ConsumerState<PhotoKeyScreen> createState() => _PhotoKeyScreenState();
}

class _PhotoKeyScreenState extends ConsumerState<PhotoKeyScreen> {
  final _input = TextEditingController();
  var _invalid = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ref
        .read(appControllerProvider.notifier)
        .setPhotoKey(_input.text);
    if (!mounted) return;
    setState(() => _invalid = !ok);
    if (ok) {
      _input.clear();
      messenger.showSnackBar(SnackBar(content: Text(l.photoKeySaved)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final pair = ref.watch(appControllerProvider).requireValue.pair!;
    final key = ref.watch(photoKeyProvider(pair.id));
    final small = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      appBar: WaveAppBar(title: Text(l.photoKeyTitle)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(l.photoKeyBody, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 20),
          switch (key) {
            AsyncData(value: final k?) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SelectableText(
                  formatPhotoKey(k),
                  key: const Key('photoKey.value'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    letterSpacing: 2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const Key('photoKey.copy'),
                  icon: const Icon(Icons.copy),
                  label: Text(l.photoKeyCopy),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    await Clipboard.setData(
                      ClipboardData(text: formatPhotoKey(k)),
                    );
                    messenger.showSnackBar(
                      SnackBar(content: Text(l.photoKeyCopied)),
                    );
                  },
                ),
                const SizedBox(height: 16),
                Text(l.photoKeyLoseNote, style: small),
              ],
            ),
            AsyncData() => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.photoKeyMissingBody, style: small),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('photoKey.input'),
                  controller: _input,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: l.photoKeyInputLabel,
                    prefixIcon: const Icon(Icons.key_outlined),
                    errorText: _invalid ? l.photoKeyInvalid : null,
                  ),
                  onChanged: (_) => setState(() => _invalid = false),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('photoKey.save'),
                  onPressed: _input.text.trim().isEmpty ? null : _save,
                  child: Text(l.photoKeySave),
                ),
              ],
            ),
            _ => const SizedBox.shrink(),
          },
        ],
      ),
    );
  }
}
