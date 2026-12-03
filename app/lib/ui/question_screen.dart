import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/questions.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'format.dart';
import 'l10n.dart';
import 'save_place_sheet.dart';

/// 相手の呼び名。分からなければ「相手」。
String _partnerName(AppLocalizations l, AppData data) =>
    data.pair?.names[data.pair?.partnerOf(data.uid)] ?? l.placePartnerFallback;

/// 02 ホームの「今日の質問」のカード (docs/DESIGN.md「答え合わせの質問」の 4 つの状態)。
class QuestionCard extends ConsumerWidget {
  const QuestionCard({super.key, required this.today});

  final TodayQuestion today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final l = context.l10n;
    final theme = Theme.of(context);
    final q = today.question;
    final partner = data.pair!.partnerOf(data.uid)!;
    final partnerName = _partnerName(l, data);
    final mine = answerOf(data, q.id, data.uid);
    final theirs = answerOf(data, q.id, partner);
    final revealed = today.stage == QuestionStage.revealed;

    Widget answerButton() => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: FilledButton(
        key: const Key('question.answer'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => AnswerScreen(question: q)),
        ),
        child: Text(l.questionAnswer),
      ),
    );

    return Card(
      key: const Key('home.question'),
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    revealed ? l.questionRevealedTitle : l.questionTodayTitle,
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(l.question(q.id), style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  ...switch (today.stage) {
                    QuestionStage.open => [answerButton()],
                    QuestionStage.partnerAnswered => [
                      Text(l.questionPartnerAnswered(partnerName)),
                      answerButton(),
                    ],
                    QuestionStage.waitingPartner => [
                      AnswerRow(name: l.questionMe, text: mine?.text ?? ''),
                      const SizedBox(height: 4),
                      Text(
                        l.questionWaitingPartner(partnerName),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                    QuestionStage.revealed => [
                      AnswerRow(name: l.questionMe, text: mine?.text ?? ''),
                      AnswerRow(
                        name: partnerName,
                        // 相手の答えを読み込んでいるあいだは空にしておく
                        text: theirs?.text ?? '',
                        addToPlaces: q.place ? theirs?.text : null,
                      ),
                    ],
                  },
                ],
              ),
            ),
            Row(
              children: [
                if (revealed)
                  Expanded(
                    child: Text(
                      l.questionNextTomorrow,
                      style: theme.textTheme.bodySmall,
                    ),
                  )
                else
                  const Spacer(),
                const QuestionHistoryButton(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 「これまでの質問」へ進むボタン。
class QuestionHistoryButton extends StatelessWidget {
  const QuestionHistoryButton({super.key});

  @override
  Widget build(BuildContext context) => TextButton(
    key: const Key('question.history'),
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const QuestionHistoryScreen()),
    ),
    child: Text('${context.l10n.questionHistory} ›'),
  );
}

/// 呼び名と答えの 1 行。[addToPlaces] があれば「行きたいに入れる」を付け、その文を場所の名前に入れて保存シートを開く。
class AnswerRow extends StatelessWidget {
  const AnswerRow({
    super.key,
    required this.name,
    required this.text,
    this.addToPlaces,
  });

  final String name;
  final String text;
  final String? addToPlaces;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final add = addToPlaces;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            // 名前の欄の幅は、文字の大きさに合わせて広げる (大きくすると名前が「け…」と切れないように)
            width: MediaQuery.textScalerOf(context).scale(72),
            child: Text(
              name,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text),
                if (add != null && add.isNotEmpty)
                  OutlinedButton.icon(
                    key: const Key('question.addToPlaces'),
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: Text(context.l10n.questionAddToPlaces),
                    onPressed: () =>
                        showSavePlaceSheet(context, initialName: add),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 10 答える。答えは書き直せないので、そのことを書いておく。
class AnswerScreen extends ConsumerStatefulWidget {
  const AnswerScreen({super.key, required this.question});

  final Question question;

  @override
  ConsumerState<AnswerScreen> createState() => _AnswerScreenState();
}

class _AnswerScreenState extends ConsumerState<AnswerScreen> {
  final _text = TextEditingController();
  var _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    await ref
        .read(appControllerProvider.notifier)
        .answerQuestion(widget.question.id, text);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return DiscardGuard(
      dirty: !_sending && _text.text.trim().isNotEmpty,
      child: Scaffold(
        appBar: AppBar(title: Text(l.questionTodayTitle)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // 問いは、ホームの質問のカードと同じ強調の面にのせる
            Card(
              color: theme.colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  l.question(widget.question.id),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: theme.colorScheme.onSecondaryContainer,
                    height: 1.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              key: const Key('question.field'),
              controller: _text,
              autofocus: true,
              minLines: 1,
              maxLines: 4,
              maxLength: Answer.maxLength,
              decoration: InputDecoration(labelText: l.questionAnswerLabel),
              onChanged: (_) => setState(() {}),
            ),
            Text(
              l.questionAnswerNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('question.submit'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _text.text.trim().isEmpty || _sending ? null : _submit,
              child: Text(l.questionAnswer),
            ),
          ],
        ),
      ),
    );
  }
}

/// 11 これまでの質問。答え合わせが済んだ質問とふたりの答えを、新しい順に並べる。
class QuestionHistoryScreen extends ConsumerWidget {
  const QuestionHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final l = context.l10n;
    final theme = Theme.of(context);
    final items = answeredQuestions(data);
    final partnerName = _partnerName(l, data);
    return Scaffold(
      appBar: AppBar(title: Text(l.questionHistory)),
      body: items.isEmpty
          ? Center(child: Text(l.questionHistoryEmpty))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 4),
              itemBuilder: (context, i) {
                final item = items[i];
                // 1 問ずつ白いカードにのせる
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatDate(l, item.completedOn),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l.question(item.question.id),
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        AnswerRow(name: l.questionMe, text: item.mine.text),
                        AnswerRow(
                          name: partnerName,
                          text: item.partner.text,
                          addToPlaces: item.question.place
                              ? item.partner.text
                              : null,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
