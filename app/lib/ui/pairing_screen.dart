import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import '../data/app_repository.dart';
import '../state/app_controller.dart';
import 'app_mark.dart';
import 'format.dart';
import 'intro_screen.dart';
import 'date_wheel_sheet.dart';
import 'l10n.dart';
import 'pick_field.dart';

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
  final _code = TextEditingController();
  DateTime? _birthday;
  var _saving = false;

  /// 「手帳への参加」(相手の招待コードで参加する) を選んでいるか。
  var _joining = false;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  String get _myName => _name.text.trim();

  bool get _ready =>
      _myName.isNotEmpty &&
      _birthday != null &&
      (!_joining || _code.text.trim().isNotEmpty);

  Future<void> _pickBirthday() async {
    final now = ref.read(clockProvider)();
    final picked = await pickDateWheel(
      context,
      title: context.l10n.pairingBirthdayLabel,
      initial: _birthday ?? DateTime(now.year - 25, now.month, now.day),
      // まだ選んでいなければ、仮の日のまま「完了」を押せない (今日が誕生日になってしまうので)
      mustTurn: _birthday == null,
      first: DateTime(1900),
      last: now,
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
    final code = _code.text.trim();
    if (code.isEmpty) return;
    FocusScope.of(context).unfocus();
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
    final hintStyle = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final buttonStyle = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(52),
      textStyle: theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
    );
    // 入力欄は、ほかの画面と同じく、ラベルを欄の枠の上に出し、左にアイコンを置く
    final fields = [
      TextField(
        key: const Key('pairing.name'),
        controller: _name,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          labelText: l.pairingNameLabel,
          prefixIcon: const Icon(Icons.person_outline),
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 16),
      // 日付は押して選ぶ。予定の日付と同じ形 (左にアイコン・右に ⌄)
      PickField(
        key: const Key('pairing.birthday'),
        labelText: l.pairingBirthdayLabel,
        icon: Icons.cake_outlined,
        value: _birthday == null ? null : formatDateWithYear(l, _birthday!),
        placeholder: l.pairingPickBirthday,
        onTap: _pickBirthday,
      ),
      if (_joining) ...[
        const SizedBox(height: 16),
        // 招待コードも同じ画面で入れる (前はボタンのあとのダイアログで入れていた)
        TextField(
          key: const Key('pairing.code'),
          controller: _code,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: l.pairingCodeLabel,
            hintText: l.pairingCodeHint,
            prefixIcon: const Icon(Icons.vpn_key_outlined),
          ),
          onChanged: (_) => setState(() {}),
        ),
      ],
      const SizedBox(height: 24),
    ];
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          if (!signedIn) const WelcomePanel(),
          SafeArea(
            top: signedIn,
            child: Padding(
              padding: EdgeInsets.fromLTRB(24, signedIn ? 24 : 28, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ログインのあとは上の面がないので、何をする画面かを見出しで書く
                  if (signedIn) ...[
                    Semantics(
                      header: true,
                      child: Text(
                        l.pairingTitle,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(l.pairingSubtitle, style: hintStyle),
                    const SizedBox(height: 20),
                  ],
                  // はじめに、作るか参加するかを選ぶ (招待された人が、気づかずに別の手帳を作らないように)
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                        value: false,
                        // 文字を大きくしても 1 行に収める (「手帳への参 / 加」と折れないように)
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            l.pairingModeCreate,
                            key: const Key('pairing.mode.create'),
                            maxLines: 1,
                          ),
                        ),
                      ),
                      ButtonSegment(
                        value: true,
                        // 文字を大きくしても 1 行に収める (「手帳への参 / 加」と折れないように)
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            l.pairingModeJoin,
                            key: const Key('pairing.mode.join'),
                            maxLines: 1,
                          ),
                        ),
                      ),
                    ],
                    selected: {_joining},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) =>
                        setState(() => _joining = v.first),
                  ),
                  const SizedBox(height: 24),
                  ...fields,
                  Text(
                    _joining ? l.pairingJoinHint : l.pairingStartHint,
                    style: hintStyle,
                  ),
                  const SizedBox(height: 12),
                  if (!_joining)
                    FilledButton(
                      key: const Key('pairing.start'),
                      style: buttonStyle,
                      onPressed: _ready && !_saving ? _start : null,
                      child: Text(l.pairingStart),
                    )
                  else
                    FilledButton.icon(
                      key: const Key('pairing.join'),
                      style: buttonStyle,
                      icon: const Icon(Icons.group_add_outlined),
                      label: Text(l.pairingJoinSubmit),
                      onPressed: _ready && !_saving ? _join : null,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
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
