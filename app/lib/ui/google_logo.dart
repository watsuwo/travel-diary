import 'package:material_ui/material_ui.dart';

/// Google のロゴ (4 色の G)。ログインのボタンとアカウントの行に使う。
/// Material のアイコンには G がない (`g_mobiledata` は通信方式の印で、小さな横棒に見える) ので、
/// 48 x 48 の形を [Path] で描く。
class GoogleLogo extends StatelessWidget {
  const GoogleLogo({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    excludeSemantics: true,
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    ),
  );
}

// 形は 48 x 48 の SVG パス。色と形は Google の G と同じ。
const _shapes = <(Color, String)>[
  (
    Color(0xFFFFC107),
    'M43.611,20.083H42V20H24v8h11.303c-1.649,4.657-6.08,8-11.303,8c-6.627,0-12-5.373-12-12'
        'c0-6.627,5.373-12,12-12c3.059,0,5.842,1.154,7.961,3.039l5.657-5.657C34.046,6.053,29.268,4,24,4'
        'C12.955,4,4,12.955,4,24c0,11.045,8.955,20,20,20c11.045,0,20-8.955,20-20'
        'C44,22.659,43.862,21.35,43.611,20.083z',
  ),
  (
    Color(0xFFFF3D00),
    'M6.306,14.691l6.571,4.819C14.655,15.108,18.961,12,24,12c3.059,0,5.842,1.154,7.961,3.039'
        'l5.657-5.657C34.046,6.053,29.268,4,24,4C16.318,4,9.656,8.337,6.306,14.691z',
  ),
  (
    Color(0xFF4CAF50),
    'M24,44c5.166,0,9.86-1.977,13.409-5.192l-6.19-5.238C29.211,35.091,26.715,36,24,36'
        'c-5.202,0-9.619-3.317-11.283-7.946l-6.522,5.025C9.505,39.556,16.227,44,24,44z',
  ),
  (
    Color(0xFF1976D2),
    'M43.611,20.083H42V20H24v8h11.303c-0.792,2.237-2.231,4.166-4.087,5.571'
        'c0.001-0.001,0.002-0.001,0.003-0.002l6.19,5.238C36.971,39.205,44,34,44,24'
        'C44,22.659,43.862,21.35,43.611,20.083z',
  ),
];

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48, size.height / 48);
    for (final (color, data) in _shapes) {
      canvas.drawPath(parseSvgPath(data), Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_GoogleLogoPainter oldDelegate) => false;
}

/// SVG のパスの文字列を [Path] にする。使うのは M m L l H h V v C c Z z だけ (G の形に足りる分)。
Path parseSvgPath(String data) {
  final path = Path();
  final tokens = RegExp(r'[MmLlHhVvCcZz]|-?\d*\.?\d+')
      .allMatches(data)
      .map((m) => m.group(0)!)
      .toList();
  var i = 0;
  var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
  var cmd = 'M';
  double next() => double.parse(tokens[i++]);
  bool isCommand(String t) => RegExp(r'^[A-Za-z]$').hasMatch(t);
  while (i < tokens.length) {
    if (isCommand(tokens[i])) cmd = tokens[i++];
    final rel = cmd == cmd.toLowerCase();
    switch (cmd.toUpperCase()) {
      case 'M':
        x = next() + (rel ? x : 0);
        y = next() + (rel ? y : 0);
        startX = x;
        startY = y;
        path.moveTo(x, y);
        // 続けて座標があれば、それは L
        cmd = rel ? 'l' : 'L';
      case 'L':
        x = next() + (rel ? x : 0);
        y = next() + (rel ? y : 0);
        path.lineTo(x, y);
      case 'H':
        x = next() + (rel ? x : 0);
        path.lineTo(x, y);
      case 'V':
        y = next() + (rel ? y : 0);
        path.lineTo(x, y);
      case 'C':
        final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
        final x1 = next() + ox, y1 = next() + oy;
        final x2 = next() + ox, y2 = next() + oy;
        x = next() + ox;
        y = next() + oy;
        path.cubicTo(x1, y1, x2, y2, x, y);
      case 'Z':
        path.close();
        x = startX;
        y = startY;
    }
  }
  return path;
}
