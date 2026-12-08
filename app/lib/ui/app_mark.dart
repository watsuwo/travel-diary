import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// アプリのアイコンと同じ図柄 (藍の地に、少し傾けた朱の日付印の二重の丸と、その中の切符の面の色の「お」)。
/// 元の図柄は assets/icon/icon.svg (100 x 100)。
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 28, this.framed = false});

  final double size;

  /// 藍の地の上に置くとき、縁を明るい線で囲んで地から浮かせる。
  final bool framed;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _AppMarkPainter(framed: framed),
  );
}

class _AppMarkPainter extends CustomPainter {
  const _AppMarkPainter({required this.framed});

  final bool framed;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 100;
    canvas.scale(k);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 100, 100),
        const Radius.circular(24),
      ),
      Paint()..color = AppTheme.ai,
    );
    if (framed) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(1.5, 1.5, 97, 97),
          const Radius.circular(23),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0x66F8FAF6),
      );
    }
    // 日付印: 中心で -10 度傾け、二重の丸を朱で
    const stampColor = Color(0xFFE0574B);
    canvas
      ..translate(50, 50)
      ..rotate(-10 * math.pi / 180)
      ..drawCircle(
        Offset.zero,
        36,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5
          ..color = stampColor,
      )
      ..drawCircle(
        Offset.zero,
        30.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = stampColor,
      )
      // 「お」: assets/icon/icon.svg と同じ線を 0.6 倍で丸の中に
      ..scale(0.6)
      ..translate(-50, -50);
    final oh = Path()
      ..moveTo(22, 36.5)
      ..cubicTo(34, 37, 46, 35.5, 55, 32)
      ..moveTo(39, 22)
      ..lineTo(39, 67)
      ..cubicTo(39, 79.5, 21.5, 79, 22, 67.5)
      ..cubicTo(22.5, 56, 45, 47.5, 59, 49)
      ..cubicTo(71.5, 50.5, 78.5, 58, 77, 66)
      ..cubicTo(75.5, 74, 67, 78, 57, 76.5);
    const face = Color(0xFFF8FAF6);
    canvas
      ..drawPath(
        oh,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = face,
      )
      ..drawCircle(const Offset(72, 31), 7, Paint()..color = face);
  }

  @override
  bool shouldRepaint(_AppMarkPainter oldDelegate) =>
      oldDelegate.framed != framed;
}
