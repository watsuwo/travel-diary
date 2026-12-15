// 思い出の写真を送っている進み具合 (docs/DESIGN.md「09 思い出の写真: 500 枚まで・送っている進み具合」)。
// 送る写真がなければ何も出さない。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/photo_store.dart';
import '../state/app_controller.dart';
import 'l10n.dart';

/// 「写真を送っています 12 / 30」と線の進み具合。送れていなければ、つながると送ることを書く。
class PhotoUploadProgressBar extends ConsumerWidget {
  const PhotoUploadProgressBar({
    super.key,
    required this.memoryId,
    this.padding = EdgeInsets.zero,
  });

  final String memoryId;

  /// 出すときだけの余白 (出さないときは場所を取らない)。
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uploads = ref.watch(photoStoreProvider).uploads;
    return ValueListenableBuilder<Map<String, PhotoUploadProgress>>(
      valueListenable: uploads,
      builder: (context, all, _) {
        final progress = all[memoryId];
        if (progress == null || progress.remaining <= 0) {
          return const SizedBox.shrink();
        }
        final l = context.l10n;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final style = theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        );
        if (progress.stalled) {
          return Padding(
            key: Key('photoUpload.$memoryId.stalled'),
            padding: padding,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.cloud_off_outlined,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l.memoryPhotosStalled(progress.remaining),
                    style: style,
                  ),
                ),
              ],
            ),
          );
        }
        final text = l.memoryPhotosSending(progress.done, progress.total);
        return Padding(
          key: Key('photoUpload.$memoryId'),
          padding: padding,
          child: Semantics(
            label: text,
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.cloud_upload_outlined,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: Text(text, style: style)),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: progress.done / progress.total,
                    minHeight: 4,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
