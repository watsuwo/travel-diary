import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/weekend_service.dart';
import '../domain/weekend.dart';
import '../state/app_controller.dart';
import '../state/weekend_controller.dart';
import 'l10n.dart';
import 'section_heading.dart';

/// 13 週末の案の設定。出かける駅 (ペアで 1 つ) と、自分の好きな過ごし方 (3 つまで)
/// (docs/DESIGN.md の「13 週末の案の設定」)。設定の「週末の案」と、ホームのカードから開く。
class WeekendSettingsScreen extends ConsumerStatefulWidget {
  const WeekendSettingsScreen({super.key});

  @override
  ConsumerState<WeekendSettingsScreen> createState() =>
      _WeekendSettingsScreenState();
}

class _WeekendSettingsScreenState extends ConsumerState<WeekendSettingsScreen> {
  final _stationText = TextEditingController();
  Station? _station;
  var _genres = <Genre>[];
  var _loaded = false;
  List<Station>? _results;
  var _searchFailed = false;
  Timer? _debounce;
  var _saving = false;

  /// いま探している文字 (遅れて届いた古い結果を出さないため)。
  var _query = '';

  WeekendService get _service => ref.read(weekendServiceProvider)!;

  @override
  void dispose() {
    _debounce?.cancel();
    _stationText.dispose();
    super.dispose();
  }

  /// はじめて設定を読めたときに、いまの駅と自分の好きな過ごし方を入れておく。
  void _fill(WeekendSettings? s, String uid) {
    if (_loaded) return;
    _loaded = true;
    if (s == null) return;
    _station = Station(id: s.stationId, name: s.stationName);
    _stationText.text = s.stationName;
    _genres = [...?s.genres[uid]];
  }

  void _onStationChanged(String text) {
    // 選んだ駅から文字を変えたら、選択を外す
    if (_station != null && text != _station!.name) {
      setState(() => _station = null);
    }
    _debounce?.cancel();
    _query = text.trim();
    if (_query.isEmpty) {
      setState(() => _results = null);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), _search);
  }

  Future<void> _search() async {
    final q = _query;
    try {
      final found = await _service.searchStations(q);
      if (!mounted || q != _query) return;
      setState(() {
        _results = found;
        _searchFailed = false;
      });
    } on WeekendException {
      if (!mounted || q != _query) return;
      setState(() {
        _results = null;
        _searchFailed = true;
      });
    }
  }

  void _choose(Station s) {
    FocusScope.of(context).unfocus();
    setState(() {
      _station = s;
      _stationText.text = s.name;
      _results = null;
      _query = '';
    });
  }

  Future<void> _save() async {
    final station = _station;
    if (station == null) return;
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _saving = true);
    try {
      await _service.saveSettings(stationId: station.id, genres: _genres);
      messenger.showSnackBar(SnackBar(content: Text(l.weekendSaved)));
      // はじめて保存したときは、その場で今週末の案ができるので、ホームに戻って見せる
      navigator.popUntil((r) => r.isFirst);
    } on WeekendException catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.error == WeekendError.tooMany
                ? l.weekendSaveTooMany
                : l.weekendSaveFailed,
          ),
        ),
      );
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _stop() async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l.weekendStop),
        content: Text(l.weekendStopBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l.commonCancel),
          ),
          TextButton(
            key: const Key('weekendSettings.stopConfirm'),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l.weekendStopConfirm),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await _service.stop();
      messenger.showSnackBar(SnackBar(content: Text(l.weekendStopped)));
      navigator.pop();
    } on WeekendException {
      messenger.showSnackBar(SnackBar(content: Text(l.weekendStopFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final uid = ref.watch(appControllerProvider).requireValue.uid;
    final settings = ref.watch(weekendProvider).value?.settings;
    if (ref.watch(weekendProvider).hasValue) _fill(settings, uid);
    final small = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final station = _station;
    final results = _results;
    return Scaffold(
      appBar: AppBar(title: Text(l.weekendTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          SectionHeading(l.weekendStation),
          TextField(
            key: const Key('weekendSettings.station'),
            controller: _stationText,
            onChanged: _onStationChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: l.weekendStation,
              hintText: l.weekendStationExample,
              suffixIcon: station != null
                  ? Icon(Icons.check, color: theme.colorScheme.primary)
                  : null,
            ),
          ),
          if (results != null && station == null)
            Card(
              key: const Key('weekendSettings.results'),
              child: results.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(l.weekendStationNoMatch),
                    )
                  : Column(
                      children: [
                        for (final s in results)
                          ListTile(
                            key: Key('weekendSettings.result.${s.id}'),
                            title: Text(s.name),
                            subtitle: s.kana.isEmpty ? null : Text(s.kana),
                            onTap: () => _choose(s),
                          ),
                      ],
                    ),
            ),
          if (_searchFailed && station == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l.weekendStationSearchFailed,
                style: small?.copyWith(color: theme.colorScheme.error),
              ),
            ),
          if (station != null && !station.isServed)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l.weekendStationNotServed,
                key: const Key('weekendSettings.notServed'),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(l.weekendStationNote, style: small),
          ),
          SectionHeading(l.weekendGenres(maxGenres)),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in Genre.values)
                FilterChip(
                  key: Key('weekendSettings.genre.${g.name}'),
                  label: Text(genreLabel(l, g)),
                  selected: _genres.contains(g),
                  // 3 つ選んだら、ほかは選べない (外すことはできる)
                  onSelected: _genres.contains(g) || _genres.length < maxGenres
                      ? (on) => setState(
                          () => _genres = on
                              ? [..._genres, g]
                              : [..._genres.where((x) => x != g)],
                        )
                      : null,
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(l.weekendGenresNote, style: small),
          ),
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('weekendSettings.save'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: station == null || _saving ? null : _save,
            child: Text(l.commonSave),
          ),
          if (settings?.active ?? false) ...[
            const SizedBox(height: 16),
            const Divider(),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('weekendSettings.stop'),
                onPressed: _stop,
                child: Text(l.weekendStop),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
