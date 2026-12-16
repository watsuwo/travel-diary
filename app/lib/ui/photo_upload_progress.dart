// 思い出の写真を足す・消すときの進み具合 (docs/DESIGN.md「10 思い出の写真: 足す・消すときの進み具合」)。
// 何もしていなければ何も出さない。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import '../state/photo_activity.dart';
import 'l10n.dart';

/// 進み具合の文。
String photoActivityText(BuildContext context, PhotoActivity a) {
  final l = context.l10n;
  return switch (a.kind) {
    PhotoActivityKind.preparing => l.memoryPhotosImporting,
    PhotoActivityKind.sending => l.memoryPhotosSending(a.done, a.total),
    PhotoActivityKind.stalled => l.memoryPhotosStalled(a.count),
    PhotoActivityKind.sent => l.memoryPhotosSent(a.count),
    PhotoActivityKind.deleting => l.memoryPhotosDeleting(a.count),
    PhotoActivityKind.deleteStalled => l.memoryPhotosDeleteStalled(a.count),
    PhotoActivityKind.deleted => l.memoryPhotosDeleted(a.count),
  };
}

/// 動き続ける (null)・伸びる (0〜1)・出さない (false) のどれか。
Object _line(PhotoActivity a) => switch (a.kind) {
  PhotoActivityKind.preparing || PhotoActivityKind.deleting => 'busy',
  PhotoActivityKind.sending => a.fraction,
  _ => false,
};

/// 前の版のテストと同じ key (送っている・送れない) を残す。
Key _keyOf(String memoryId, PhotoActivity a) => switch (a.kind) {
  PhotoActivityKind.sending => Key('photoUpload.$memoryId'),
  PhotoActivityKind.stalled => Key('photoUpload.$memoryId.stalled'),
  _ => Key('photoActivity.$memoryId.${a.kind.name}'),
};

class _Leading extends StatelessWidget {
  const _Leading(this.activity, {required this.size});
  final PhotoActivity activity;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurfaceVariant;
    return SizedBox.square(
      dimension: size,
      child: switch (activity.kind) {
        PhotoActivityKind.preparing || PhotoActivityKind.deleting => Padding(
          padding: EdgeInsets.all(size / 8),
          child: CircularProgressIndicator(strokeWidth: 2, color: muted),
        ),
        PhotoActivityKind.sending => Icon(
          Icons.cloud_upload_outlined,
          size: size,
          color: muted,
        ),
        PhotoActivityKind.stalled || PhotoActivityKind.deleteStalled => Icon(
          Icons.cloud_off_outlined,
          size: size,
          color: muted,
        ),
        PhotoActivityKind.sent || PhotoActivityKind.deleted => Icon(
          Icons.check_circle,
          size: size,
          color: scheme.primary,
        ),
      },
    );
  }
}

/// 送っている数字 (12 / 30) が変わるたびには読み上げず、状態が変わったときだけ読み上げる。
Widget _announce(PhotoActivity a, String text, Widget child) => Semantics(
  liveRegion: a.kind != PhotoActivityKind.sending,
  label: text,
  excludeSemantics: true,
  child: child,
);

Widget _switcher(BuildContext context, Widget child) {
  final reduce = MediaQuery.disableAnimationsOf(context);
  return AnimatedSize(
    duration: reduce ? Duration.zero : const Duration(milliseconds: 200),
    curve: Curves.easeOut,
    alignment: Alignment.topCenter,
    child: AnimatedSwitcher(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 200),
      child: child,
    ),
  );
}

/// 切符の中など、ほかの文字に続けて出す 1 行と線。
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
    final a = ref.watch(photoActivityProvider.select((m) => m[memoryId]));
    if (a == null) return _switcher(context, const SizedBox.shrink());
    final theme = Theme.of(context);
    final text = photoActivityText(context, a);
    final line = _line(a);
    return _switcher(
      context,
      Padding(
        key: _keyOf(memoryId, a),
        padding: padding,
        child: _announce(
          a,
          text,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Leading(a, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      text,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              if (line != false) ...[
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: line is double ? line : null,
                    minHeight: 4,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 画面の下に固定するバー (思い出の詳細)。スクロールしても隠れない。上の縁が線の進み具合。
class PhotoActivityBar extends ConsumerWidget {
  const PhotoActivityBar({super.key, required this.memoryId});

  final String memoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(photoActivityProvider.select((m) => m[memoryId]));
    if (a == null) return _switcher(context, const SizedBox.shrink());
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = photoActivityText(context, a);
    final line = _line(a);
    return _switcher(
      context,
      Material(
        key: _keyOf(memoryId, a),
        color: scheme.surfaceContainer,
        child: SafeArea(
          top: false,
          child: _announce(
            a,
            text,
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 3,
                  child: line == false
                      ? Divider(height: 1, color: scheme.outlineVariant)
                      : LinearProgressIndicator(
                          value: line is double ? line : null,
                          minHeight: 3,
                          backgroundColor: scheme.outlineVariant,
                        ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    child: Row(
                      children: [
                        _Leading(a, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            text,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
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

/// まだ相手に届いていない写真の右下の印。送っている途中は丸の進み具合、待っているあいだは ⇪、
/// 送れないときは雲に斜線。届いたら消える。
class PhotoUnsentBadge extends ConsumerWidget {
  const PhotoUnsentBadge({
    super.key,
    required this.path,
    required this.memoryId,
  });

  final String path;
  final String memoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(photoStoreProvider);
    return ValueListenableBuilder(
      valueListenable: store.pendingPhotos,
      builder: (context, pending, _) {
        if (!pending.containsKey(path)) return const SizedBox.shrink();
        final fraction = pending[path];
        final stalled =
            fraction == null &&
            (store.uploads.value[memoryId]?.stalled ?? false);
        const white = Colors.white;
        return Container(
          key: Key('photoUnsent.$path'),
          width: 24,
          height: 24,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0x99000000),
            border: Border.all(color: Colors.white, width: 1.5),
          ),
          child: fraction != null
              ? CircularProgressIndicator(
                  value: fraction,
                  strokeWidth: 2,
                  color: white,
                  backgroundColor: const Color(0x4DFFFFFF),
                )
              : Icon(
                  stalled
                      ? Icons.cloud_off_outlined
                      : Icons.cloud_upload_outlined,
                  size: 14,
                  color: white,
                ),
        );
      },
    );
  }
}
