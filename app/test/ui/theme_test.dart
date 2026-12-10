import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/ui/theme.dart';

/// WCAG のコントラスト比。
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final (hi, lo) = la > lb ? (la, lb) : (lb, la);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final (name, scheme) in [
    ('ライト', AppTheme.lightScheme),
    ('ダーク', AppTheme.darkScheme),
  ]) {
    group(name, () {
      // 小さい文字が読める 4.5 以上 (WCAG AA)
      test('背景とカードの上の文字が読める', () {
        for (final bg in [scheme.surface, scheme.surfaceContainerLow]) {
          expect(contrast(scheme.onSurface, bg), greaterThanOrEqualTo(4.5));
          expect(
            contrast(scheme.onSurfaceVariant, bg),
            greaterThanOrEqualTo(4.5),
          );
        }
      });

      test('主ボタンと下のタブは明暗ともミントに青緑を使う', () {
        final theme = scheme.brightness == Brightness.light
            ? AppTheme.light
            : AppTheme.dark;
        final button = theme.filledButtonTheme.style!;
        expect(button.backgroundColor!.resolve({}), AppTheme.mint);
        expect(button.foregroundColor!.resolve({}), AppTheme.petrol);
        expect(theme.navigationBarTheme.indicatorColor, AppTheme.mint);
        expect(
          theme.navigationBarTheme.iconTheme!.resolve({
            WidgetState.selected,
          })!.color,
          AppTheme.petrol,
        );
        expect(
          contrast(AppTheme.petrol, AppTheme.mint),
          greaterThanOrEqualTo(4.5),
        );
      });
      test('メインの色の上の文字が読める', () {
        expect(
          contrast(scheme.onPrimary, scheme.primary),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('薄い青緑の面の上の文字が読める', () {
        expect(
          contrast(scheme.onPrimaryContainer, scheme.primaryContainer),
          greaterThanOrEqualTo(4.5),
        );
      });

      // ローズは「あと何日」などの文字にも使うので、地と切符の面の上で 4.5 以上
      test('ローズの文字が地と切符の面の上で読める', () {
        for (final bg in [scheme.surface, scheme.surfaceContainerLow]) {
          expect(contrast(scheme.tertiary, bg), greaterThanOrEqualTo(4.5));
        }
      });

      // 赤 (危ない操作・エラー) は文字と線に使うので、地と切符の面の上で 4.5 以上。
      // ローズ (tertiary) と見分けられるよう、色相を 15 度以上離す
      test('赤の文字が読め、ローズと見分けられる', () {
        for (final bg in [scheme.surface, scheme.surfaceContainerLow]) {
          expect(contrast(scheme.error, bg), greaterThanOrEqualTo(4.5));
        }
        final rose = HSLColor.fromColor(scheme.tertiary).hue;
        final red = HSLColor.fromColor(scheme.error).hue;
        final diff = (rose - red).abs();
        expect(diff > 180 ? 360 - diff : diff, greaterThanOrEqualTo(15));
      });

      test('強調の面の上の文字が読める', () {
        expect(
          contrast(scheme.onSecondaryContainer, scheme.secondaryContainer),
          greaterThanOrEqualTo(4.5),
        );
      });
    });
  }

  // 選んだ札はミントの地に青緑の文字、押すだけの札 (並べ替え) と選んでいない札は青緑の文字
  testWidgets('札の文字の色は、選んでいるかで変わる', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Column(
            children: [
              ActionChip(label: const Text('並べ替え'), onPressed: () {}),
              FilterChip(
                label: const Text('選んだ'),
                selected: true,
                onSelected: (_) {},
              ),
              FilterChip(
                label: const Text('選んでいない'),
                selected: false,
                onSelected: (_) {},
              ),
            ],
          ),
        ),
      ),
    );
    Color? colorOf(String text) =>
        t.renderObject<RenderParagraph>(find.text(text)).text.style?.color;
    final scheme = AppTheme.lightScheme;
    expect(colorOf('並べ替え'), scheme.onSurface);
    expect(colorOf('選んだ'), scheme.onSecondaryContainer);
    expect(colorOf('選んでいない'), scheme.onSurface);
  });

  test('文字はすべて Noto Sans JP', () {
    expect(
      AppTheme.light.textTheme.bodyMedium?.fontFamily,
      AppTheme.fontFamily,
    );
    expect(
      AppTheme.dark.textTheme.displaySmall?.fontFamily,
      AppTheme.fontFamily,
    );
  });
}
