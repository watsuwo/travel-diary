import 'package:material_ui/material_ui.dart';

/// まだ何もない画面 (はじめて開いた行きたい・思い出など)。何の画面かを短く言い、押すところを説明の直下に置く
/// (docs/DESIGN.md「空の画面」)。[action] は主な操作、[secondary] は文字だけの補助の操作。
class EmptyGuide extends StatelessWidget {
  const EmptyGuide({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.action,
    this.secondary,
  });

  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: scheme.secondaryContainer,
              child: Icon(icon, size: 32, color: scheme.primary),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            if (body case final b?) ...[
              const SizedBox(height: 8),
              Text(
                b,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
            if (secondary != null) ...[const SizedBox(height: 4), secondary!],
          ],
        ),
      ),
    );
  }
}
