import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// アプリのアイコンと同じ図柄 (テラコッタの地に、傾けた生成りの写真と、テラコッタのピン)。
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
    // 写真 (ポラロイド): assets/icon/icon.svg と同じ。6 度傾け、からしの写真面にテラコッタのピン
    canvas
      ..save()
      ..translate(50, 50)
      ..rotate(-6 * math.pi / 180)
      ..translate(-50, -50)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(10, 7, 80, 86),
          const Radius.circular(3),
        ),
        Paint()..color = const Color(0xFFFBF8F1),
      )
      ..drawRect(
        const Rect.fromLTWH(16, 13, 68, 58),
        Paint()..color = const Color(0xFFD9A441),
      );
    // ピン: 先が (50,62.75)、上は半径 16 の円 (中心 (50,37.25))。穴は写真面の色
    final pin = Path()
      ..moveTo(50, 62.75)
      ..lineTo(37.7, 47.5)
      ..arcToPoint(
        const Offset(62.3, 47.5),
        radius: const Radius.circular(16),
        largeArc: true,
      )
      ..close();
    canvas
      ..drawPath(pin, Paint()..color = AppTheme.terracotta)
      ..drawCircle(
        const Offset(50, 35.5),
        6,
        Paint()..color = const Color(0xFFD9A441),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_AppMarkPainter oldDelegate) =>
      oldDelegate.framed != framed;
}
