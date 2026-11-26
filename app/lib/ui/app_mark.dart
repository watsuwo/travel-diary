import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// アプリのアイコン「てくてく」と同じ図柄 (テラコッタの地に、四角い点の道と、からしのピン)。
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
    // 道: assets/icon/icon.svg と同じく (30,80)→(46,80)→(46,56)→(66,56)→(66,52) に 8 おきの四角い点。
    // 小さく出すので、点はアイコン (4) より大きくする
    final paper = Paint()..color = const Color(0xFFFBF8F1);
    const points = [
      Offset(30, 80),
      Offset(38, 80),
      Offset(46, 80),
      Offset(46, 72),
      Offset(46, 64),
      Offset(46, 56),
      Offset(54, 56),
      Offset(62, 56),
      Offset(66, 52),
    ];
    for (final p in points) {
      canvas.drawRect(Rect.fromCenter(center: p, width: 6, height: 6), paper);
    }
    // 出発点の四角
    canvas.drawRect(const Rect.fromLTWH(16, 76, 8, 8), paper);
    // ピン: 先が (66,50)、上は半径 14 の円
    final pin = Path()
      ..moveTo(66, 50)
      ..lineTo(54, 27)
      ..arcToPoint(
        const Offset(78, 27),
        radius: const Radius.circular(14),
        largeArc: true,
      )
      ..close();
    canvas.drawPath(pin, Paint()..color = const Color(0xFFD9A441));
    canvas.drawCircle(
      const Offset(66, 20),
      5,
      Paint()..color = AppTheme.terracotta,
    );
  }

  @override
  bool shouldRepaint(_AppMarkPainter oldDelegate) =>
      oldDelegate.framed != framed;
}
