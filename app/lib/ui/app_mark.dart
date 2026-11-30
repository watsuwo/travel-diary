import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// アプリのアイコンと同じ図柄 (テラコッタの地に、生成りの大きなピン)。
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
    // ピン: assets/icon/icon.svg と同じ。先が (50,91)、上は半径 32 の円 (中心 (50,40))
    final pin = Path()
      ..moveTo(50, 91)
      ..lineTo(25.4, 60.5)
      ..arcToPoint(
        const Offset(74.6, 60.5),
        radius: const Radius.circular(32),
        largeArc: true,
      )
      ..close();
    canvas.drawPath(pin, Paint()..color = const Color(0xFFFBF8F1));
    // ピンの穴 (地の色の円)
    canvas.drawCircle(
      const Offset(50, 40),
      13,
      Paint()..color = AppTheme.terracotta,
    );
  }

  @override
  bool shouldRepaint(_AppMarkPainter oldDelegate) =>
      oldDelegate.framed != framed;
}
