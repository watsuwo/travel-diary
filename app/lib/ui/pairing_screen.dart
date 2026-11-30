import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import '../data/app_repository.dart';
import '../state/app_controller.dart';
import 'app_mark.dart';
import 'section_heading.dart';
import 'format.dart';
import 'intro_screen.dart';
import 'l10n.dart';
import 'text_input_dialog.dart';

/// 01 ペアリング。はじめに「手帳の作成」と「手帳への参加」を選ぶ。
/// 作成も参加も、はじめに呼び名と自分の誕生日を入れる (どちらも必須)。
/// 呼び名は、ログインで受け取った名前を入れた状態で出す (直せる)。誕生日は記念日に登録する。
/// 作成は相手を待たずに使い始められる。参加は、相手から届いた招待コードで参加する。
/// 付き合った日は、はじめには聞かない (設定であとから入れる)。
class PairingScreen extends ConsumerStatefulWidget {
  const PairingScreen({super.key});

  @override
  ConsumerState<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends ConsumerState<PairingScreen> {
  late final _name = TextEditingController(
    text: ref.read(accountServiceProvider)?.displayName ?? '',
  );
  DateTime? _birthday;
  var _saving = false;

  /// 「手帳への参加」(相手の招待コードで参加する) を選んでいるか。
  var _joining = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _myName => _name.text.trim();

  bool get _ready => _myName.isNotEmpty && _birthday != null;

  Future<void> _pickBirthday() async {
    final now = ref.read(clockProvider)();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthday ?? DateTime(now.year - 25, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: context.l10n.pairingBirthdayLabel,
    );
    if (picked != null) setState(() => _birthday = picked);
  }

  Future<void> _start() async {
    setState(() => _saving = true);
    // 手帳ができたらホームに替わるので、その前に使い方を見せることにしておく
    ref.read(introPendingProvider.notifier).show();
    await ref
        .read(appControllerProvider.notifier)
        .createPair(myName: _myName, birthday: _birthday!);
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
      ref.read(introPendingProvider.notifier).show();
      await controller.joinPair(
        code: code,
        myName: _myName,
        birthday: _birthday!,
      );
    } on PairJoinException catch (e) {
      ref.read(introPendingProvider.notifier).done();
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
    // 00 ログインで紹介を見せたあとなら、ここでは出さない (同じ紹介を 2 回見せない)
    final signedIn = ref.watch(accountServiceProvider) != null;
    final hintStyle = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final buttonStyle = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(52),
      textStyle: theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
    );
    final nameField = [
      _Step(number: 1, label: l.pairingNameLabel),
      TextField(
        key: const Key('pairing.name'),
        controller: _name,
        textInputAction: TextInputAction.done,
        decoration: _fieldDecoration(scheme),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 24),
      _Step(number: 2, label: l.pairingBirthdayLabel),
      // 日付は押して選ぶ。入力欄と同じ形にして、押せることが分かるようにする
      InkWell(
        key: const Key('pairing.birthday'),
        onTap: _pickBirthday,
        borderRadius: BorderRadius.circular(14),
        child: InputDecorator(
          decoration: _fieldDecoration(scheme).copyWith(
            suffixIcon: Icon(
              Icons.calendar_month_outlined,
              color: scheme.primary,
            ),
          ),
          child: Text(
            _birthday == null
                ? l.pairingPickBirthday
                : formatDateWithYear(l, _birthday!),
            style: theme.textTheme.bodyLarge?.copyWith(
              color: _birthday == null
                  ? scheme.onSurfaceVariant
                  : scheme.onSurface,
            ),
          ),
        ),
      ),
      const SizedBox(height: 32),
    ];
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          if (!signedIn) const WelcomePanel(),
          SafeArea(
            top: signedIn,
            child: Padding(
              padding: EdgeInsets.fromLTRB(24, signedIn ? 16 : 28, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // はじめに、作るか参加するかを選ぶ (招待された人が、気づかずに別の手帳を作らないように)
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                        value: false,
                        label: Text(
                          l.pairingModeCreate,
                          key: const Key('pairing.mode.create'),
                        ),
                      ),
                      ButtonSegment(
                        value: true,
                        label: Text(
                          l.pairingModeJoin,
                          key: const Key('pairing.mode.join'),
                        ),
                      ),
                    ],
                    selected: {_joining},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) =>
                        setState(() => _joining = v.first),
                  ),
                  const SizedBox(height: 24),
                  if (!_joining) ...[
                    ...nameField,
                    FilledButton(
                      key: const Key('pairing.start'),
                      style: buttonStyle,
                      onPressed: _ready && !_saving ? _start : null,
                      child: Text(l.pairingStart),
                    ),
                    const SizedBox(height: 12),
                    Text(l.pairingStartHint, style: hintStyle),
                    const SizedBox(height: 8),
                    Text(l.pairingCreateModeHint, style: hintStyle),
                  ] else ...[
                    Text(l.pairingJoinHint, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 20),
                    ...nameField,
                    FilledButton.icon(
                      key: const Key('pairing.join'),
                      style: buttonStyle,
                      icon: const Icon(Icons.group_add_outlined),
                      label: Text(l.pairingJoin),
                      onPressed: _ready && !_saving ? _join : null,
                    ),
                  ],
                  // どういうアプリかを、いつか・これから・これまでの流れで見せる
                  SectionHeading(
                    l.pairingFeaturesHeading,
                    padding: const EdgeInsets.fromLTRB(2, 40, 2, 14),
                  ),
                  _FeatureRoute(
                    features: [
                      (
                        icon: Icons.favorite_border,
                        label: l.pairingFeaturePlacesLabel,
                        title: l.pairingFeaturePlacesTitle,
                        body: l.pairingFeaturePlacesBody,
                      ),
                      (
                        icon: Icons.event_available_outlined,
                        label: l.pairingFeaturePlansLabel,
                        title: l.pairingFeaturePlansTitle,
                        body: l.pairingFeaturePlansBody,
                      ),
                      (
                        icon: Icons.photo_library_outlined,
                        label: l.pairingFeatureMemoriesLabel,
                        title: l.pairingFeatureMemoriesTitle,
                        body: l.pairingFeatureMemoriesBody,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 入力欄の形 (地・線・角はテーマ)。
  static InputDecoration _fieldDecoration(ColorScheme scheme) =>
      const InputDecoration(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      );
}

/// はじめに出す面。アイコンと同じテラコッタの地に、てくてくの印・アプリの名前・ひとこと。
/// 00 ログインの上に置く。ログインのない版 (Firebase につないでいない) では 01 ペアリングの上に置く。
class WelcomePanel extends StatelessWidget {
  const WelcomePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    final on = theme.colorScheme.onPrimaryContainer;
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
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

/// できることの 3 つ。左に丸いアイコンを縦に並べ、あいだをアイコンの道と同じ四角い点でつなぐ。
class _FeatureRoute extends StatelessWidget {
  const _FeatureRoute({required this.features});

  final List<({IconData icon, String label, String title, String body})>
  features;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      children: [
        for (final (i, f) in features.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 44,
                  child: Column(
                    children: [
                      ExcludeSemantics(
                        child: CircleAvatar(
                          radius: 22,
                          backgroundColor: scheme.secondaryContainer,
                          child: Icon(f.icon, color: scheme.primary),
                        ),
                      ),
                      if (i < features.length - 1)
                        Expanded(
                          child: CustomPaint(
                            size: const Size(4, double.infinity),
                            painter: _VerticalRoute(
                              scheme.primary.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: 2,
                      bottom: i < features.length - 1 ? 18 : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          f.label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                          ),
                        ),
                        Text(f.title, style: theme.textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          f.body,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 縦の四角い点の道。
class _VerticalRoute extends CustomPainter {
  _VerticalRoute(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final x = size.width / 2 - 2;
    for (var y = 6.0; y + 4 <= size.height - 2; y += 9) {
      canvas.drawRect(Rect.fromLTWH(x, y, 4, 4), paint);
    }
  }

  @override
  bool shouldRepaint(_VerticalRoute oldDelegate) => oldDelegate.color != color;
}
