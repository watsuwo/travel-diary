import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// アプリのアイコンと同じ図柄 (テラコッタの地に、生成りの「お」と、右上の点のからしのピン)。
/// 元の図柄は assets/icon/icon.svg (100 x 100)。
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 28, this.framed = false});

  final double size;

  /// テラコッタの地の上に置くとき、縁を生成りの線で囲んで地から浮かせる。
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
      Paint()..color = AppTheme.terracotta,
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
          ..color = const Color(0x66FBF8F1),
      );
    }
    // 「お」: assets/icon/icon.svg と同じ線 (横画と、縦画から回って右下へ払う線)
    final oh = Path()
      ..moveTo(22, 36.5)
      ..cubicTo(34, 37, 46, 35.5, 55, 32)
      ..moveTo(39, 22)
      ..lineTo(39, 67)
      ..cubicTo(39, 79.5, 21.5, 79, 22, 67.5)
      ..cubicTo(22.5, 56, 45, 47.5, 59, 49)
      ..cubicTo(71.5, 50.5, 78.5, 58, 77, 66)
      ..cubicTo(75.5, 74, 67, 78, 57, 76.5);
    canvas.drawPath(
      oh,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFF6F0E5),
    );
    // 右上の点はからしのピン: 先が (71,43)、上は半径 9.4 の円 (中心 (71,27.6))。穴は地の色
    final pin = Path()
      ..moveTo(71, 43)
      ..lineTo(63.6, 33.4)
      ..arcToPoint(
        const Offset(78.4, 33.4),
        radius: const Radius.circular(9.4),
        largeArc: true,
      )
      ..close();
    canvas
      ..drawPath(pin, Paint()..color = const Color(0xFFD9A441))
      ..drawCircle(
        const Offset(71, 27.6),
        3.2,
        Paint()..color = AppTheme.terracotta,
      );
  }

  @override
  bool shouldRepaint(_AppMarkPainter oldDelegate) =>
      oldDelegate.framed != framed;
}
