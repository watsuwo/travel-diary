// 日付・記念日・タグの表示が、日本語と英語でそれぞれの形になるか。
// アプリと同じ delegate で文言と日付の書式のデータを読み込んでから確かめる。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/anniversary.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/format.dart';
import 'package:odekake_techo/ui/l10n.dart';

Future<AppLocalizations> load(WidgetTester t, Locale locale) async {
  late AppLocalizations l;
  await t.pumpWidget(
    Localizations(
      locale: locale,
      delegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      child: Builder(
        builder: (context) {
          l = context.l10n;
          return const SizedBox();
        },
      ),
    ),
  );
  await t.pumpAndSettle();
  return l;
}

void main() {
  // 2024-05-04 は土曜
  final d = DateTime(2024, 5, 4);
  final today = DateTime(2024, 5, 1, 10);

  testWidgets('日本語の日付', (t) async {
    final l = await load(t, const Locale('ja'));
    expect(formatDate(l, d), '5月4日(土)');
    expect(formatDateWithYear(l, d), '2024年5月4日(土)');
    expect(formatMonth(l, d), '2024年5月');
    expect(formatRelative(l, DateTime(2024, 5, 1), today), '今日');
    expect(formatRelative(l, DateTime(2024, 5, 2), today), '明日');
    expect(formatRelative(l, d, today), 'あと3日');
    expect(formatRelative(l, DateTime(2024, 4, 28), today), '3日前');
    expect(formatDateWithRelative(l, d, today), '5月4日(土)・あと3日');
  });

  testWidgets('英語の日付', (t) async {
    final l = await load(t, const Locale('en'));
    expect(formatDate(l, d), 'Sat, May 4');
    expect(formatDateWithYear(l, d), 'Sat, May 4, 2024');
    expect(formatMonth(l, d), 'May 2024');
    expect(formatRelative(l, DateTime(2024, 5, 1), today), 'Today');
    expect(formatRelative(l, DateTime(2024, 5, 2), today), 'Tomorrow');
    expect(formatRelative(l, d, today), 'In 3 days');
    expect(formatRelative(l, DateTime(2024, 4, 30), today), '1 day ago');
    expect(formatRelative(l, DateTime(2024, 4, 28), today), '3 days ago');
    expect(formatDateWithRelative(l, d, today), 'Sat, May 4 · In 3 days');
  });

  testWidgets('記念日とタグの表示名', (t) async {
    var l = await load(t, const Locale('ja'));
    expect(
      anniversaryLabel(l, Anniversary(d, AnniversaryKind.monthly, 3)),
      '3か月記念日',
    );
    expect(
      anniversaryLabel(l, Anniversary(d, AnniversaryKind.yearly, 1)),
      '1周年',
    );
    expect(
      anniversaryLabel(l, Anniversary(d, AnniversaryKind.hundredDays, 100)),
      '100日目',
    );
    expect(PlaceTag.values.map((t) => placeTagLabel(l, t)), [
      'ご飯',
      'お店',
      '観光',
      '自然',
      '旅行',
      'その他',
    ]);

    l = await load(t, const Locale('en'));
    expect(
      anniversaryLabel(l, Anniversary(d, AnniversaryKind.monthly, 1)),
      '1-month anniversary',
    );
    expect(
      anniversaryLabel(l, Anniversary(d, AnniversaryKind.yearly, 2)),
      '2-year anniversary',
    );
    expect(
      anniversaryLabel(l, Anniversary(d, AnniversaryKind.hundredDays, 200)),
      'Day 200',
    );
    expect(PlaceTag.values.map((t) => placeTagLabel(l, t)), [
      'Food',
      'Shops',
      'Sightseeing',
      'Nature',
      'Trips',
      'Other',
    ]);
  });
}
