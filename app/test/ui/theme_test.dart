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

      test('メインの色の上の文字が読める', () {
        expect(
          contrast(scheme.onPrimary, scheme.primary),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('大きなテラコッタの面の上の文字が読める', () {
        expect(
          contrast(scheme.onPrimaryContainer, scheme.primaryContainer),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('祝日の色が、背景とカードの上で文字として読める', () {
        for (final bg in [scheme.surface, scheme.surfaceContainerLow]) {
          expect(contrast(scheme.holiday, bg), greaterThanOrEqualTo(4.5));
        }
      });

      test('強調の面の上の文字が読める', () {
        expect(
          contrast(scheme.onSecondaryContainer, scheme.secondaryContainer),
          greaterThanOrEqualTo(4.5),
        );
      });
    });
  }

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
