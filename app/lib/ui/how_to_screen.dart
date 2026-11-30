import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'section_heading.dart';

/// 設定 → 使い方。いつか (貯める) → これから (予定にする) → これまで (思い出に残す) の順に、
/// できることと、ほかのアプリからの共有のしかたを短く書く (docs/DESIGN.md「使い方」)。
class HowToScreen extends StatelessWidget {
  const HowToScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget section(IconData icon, String title, List<Widget> body) => Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: scheme.secondaryContainer,
              child: Icon(icon, color: scheme.primary),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 6),
                  ...body,
                ],
              ),
            ),
          ],
        ),
      ),
    );
    Text body(String text) => Text(text, style: theme.textTheme.bodyMedium);
    Widget step(int n, String text) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 22,
            child: Text(
              '$n',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(child: body(text)),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l.howToTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SectionHeading(l.howToShareHeading),
          section(Icons.ios_share, l.howToShareTitle, [
            step(1, l.howToShareStep1),
            step(2, l.howToShareStep2),
            step(3, l.howToShareStep3),
            const SizedBox(height: 8),
            body(l.howToShareSources),
          ]),
          SectionHeading(l.howToFlowHeading),
          section(Icons.favorite_border, l.howToPlacesTitle, [
            body(l.howToPlacesBody),
          ]),
          section(Icons.event_available_outlined, l.howToPlansTitle, [
            body(l.howToPlansBody),
          ]),
          section(Icons.photo_library_outlined, l.howToMemoriesTitle, [
            body(l.howToMemoriesBody),
          ]),
          section(Icons.wb_sunny_outlined, l.howToWeekendTitle, [
            body(l.howToWeekendBody),
          ]),
        ],
      ),
    );
  }
}
