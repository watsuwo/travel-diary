import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/questions.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'format.dart';
import 'l10n.dart';
import 'save_place_sheet.dart';
import 'app_mark.dart';

/// 相手の呼び名。分からなければ「相手」。
String _partnerName(AppLocalizations l, AppData data) =>
    data.pair?.names[data.pair?.partnerOf(data.uid)] ?? l.placePartnerFallback;

/// 今日の質問の節。カードにのせず、上に区切りの線を引いた地の上に、小さな見出しと中身を並べる
/// (ホームのまだ答えていない質問と、答えたあとの質問で同じ形)。
class QuestionSection extends StatelessWidget {
  const QuestionSection({
    super.key,
    required this.label,
    required this.children,
  });

  /// 小さな見出し (「今日の質問」「お互いの答え」)。
  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(height: 1),
          const SizedBox(height: 14),
          Semantics(
            header: true,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

/// 「答える」。青緑の線のボタンで、問いの右に置く。押すと 10 答える。
class AnswerQuestionButton extends StatelessWidget {
  const AnswerQuestionButton({super.key, required this.question});

  final Question question;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    key: const Key('question.answer'),
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 18),
    ),
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => AnswerScreen(question: question)),
    ),
    child: Text(context.l10n.questionAnswer),
  );
}

/// 02 ホームの「今日の質問」の節 (docs/DESIGN.md「今日の質問」の 4 つの状態)。
class QuestionCard extends ConsumerWidget {
  const QuestionCard({super.key, required this.today});

  final TodayQuestion today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final l = context.l10n;
    final theme = Theme.of(context);
    final soft = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final q = today.question;
    final partner = data.pair!.partnerOf(data.uid)!;
    final partnerName = _partnerName(l, data);
    final mine = answerOf(data, q.id, data.uid);
    final theirs = answerOf(data, q.id, partner);
    final revealed = today.stage == QuestionStage.revealed;
    final canAnswer =
        today.stage == QuestionStage.open ||
        today.stage == QuestionStage.partnerAnswered;
    final question = Text(
      l.question(q.id),
      style: theme.textTheme.titleMedium?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.4,
      ),
    );

    return QuestionSection(
      key: const Key('home.question'),
      label: revealed ? l.questionRevealedTitle : l.questionTodayTitle,
      children: [
        // まだ答えていなければ、「答える」を問いの右に置く
        if (canAnswer)
          Row(
            children: [
              Expanded(child: question),
              const SizedBox(width: 12),
              AnswerQuestionButton(question: q),
            ],
          )
        else
          question,
        const SizedBox(height: 8),
        ...switch (today.stage) {
          QuestionStage.open => const <Widget>[],
          QuestionStage.partnerAnswered => [
            Text(
              l.questionPartnerAnswered(partnerName),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          QuestionStage.waitingPartner => [
            AnswerRow(name: l.questionMe, text: mine?.text ?? ''),
            const SizedBox(height: 4),
            Text(l.questionWaitingPartner(partnerName), style: soft),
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
        Row(
          children: [
            if (revealed)
              Expanded(child: Text(l.questionNextTomorrow, style: soft))
            else
              const Spacer(),
            const QuestionHistoryButton(),
          ],
        ),
      ],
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
    final scheme = theme.colorScheme;
    final initial = name.characters.isEmpty ? '' : name.characters.first;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 呼び名の頭の 1 文字を丸に入れ、だれの答えかを形で分ける (前は名前の文字だけで、答えと見分けにくかった)
          ExcludeSemantics(
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primaryContainer,
              ),
              child: Text(
                initial,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(text, style: theme.textTheme.bodyLarge),
                if (add != null && add.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    key: const Key('question.addToPlaces'),
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: Text(context.l10n.questionAddToPlaces),
                    onPressed: () =>
                        showSavePlaceSheet(context, initialName: add),
                  ),
                ],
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
        appBar: WaveAppBar(
          title: Text(l.questionTodayTitle),
          actions: [
            if (MediaQuery.sizeOf(context).width >= 360 &&
                MediaQuery.textScalerOf(context).scale(22) < 29)
              const Padding(
                padding: EdgeInsets.only(right: 16),
                child: WalkingPair(PairPose.question, width: 80),
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // 問いは、ホームの今日の質問と同じく、カードにのせず大きく太く
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                l.question(widget.question.id),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.5,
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

/// 11 これまでの質問。ふたりとも答えた質問とふたりの答えを、新しい順に並べる。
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
      appBar: WaveAppBar(title: Text(l.questionHistory)),
      body: items.isEmpty
          ? Center(child: Text(l.questionHistoryEmpty))
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              itemCount: items.length,
              // 1 問ずつカードにのせず、地の上に細い線で区切る
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final item = items[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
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
                );
              },
            ),
    );
  }
}
