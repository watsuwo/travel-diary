import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// 短い画面では予定や入力欄に高さを譲る。
bool hasRoomForHeader(BuildContext context) =>
    MediaQuery.sizeOf(context).height >= 640;

/// ホームを含む全タブで、タイトルの位置を端末の安全領域から揃える。
class TabHeading extends StatelessWidget {
  const TabHeading({super.key, required this.label, this.icon, this.pose});
  static const height = 72.0;
  final String label;

  /// 見出しの左に置くタブの印 (下のタブと同じ形)。
  final IconData? icon;
  final PairPose? pose;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Row(
        children: [
          if (icon case final icon?) ...[
            ExcludeSemantics(child: Icon(icon, color: Colors.white, size: 27)),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Semantics(
              header: true,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (pose case final illustration?)
            WalkingPair(
              illustration,
              width: MediaQuery.textScalerOf(context).scale(24) < 34 ? 94 : 62,
            ),
        ],
      ),
    ),
  );
}

enum PairPose { walk, map, search, camera, flag, question }

/// 隣の見出しや操作の読み上げを邪魔しない装飾。原画は 160 × 96。
class WalkingPair extends StatefulWidget {
  const WalkingPair(this.pose, {super.key, this.width = 112});

  final PairPose pose;
  final double width;

  /// 開いたときの動きのあとも、ゆっくり上下にゆれて、ときどきまばたきする。
  /// ずっと動くので、止まるのを待つテスト (pumpAndSettle) では false にする (test/flutter_test_config.dart)。
  static bool idle = true;

  @override
  State<WalkingPair> createState() => _WalkingPairState();
}

class _WalkingPairState extends State<WalkingPair>
    with TickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 960),
  );

  /// ずっと続く小さな動き。1 周 4.8 秒 (上下に 2 回ゆれ、最後にまばたき)。
  late final _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4800),
  );
  bool _enabled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (enabled == _enabled) return;
    _enabled = enabled;
    if (enabled) {
      _motion.forward(from: 0);
      if (WalkingPair.idle) _idle.repeat();
    } else {
      _motion.reset();
      _idle.reset();
    }
  }

  @override
  void didUpdateWidget(WalkingPair oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_enabled && oldWidget.pose != widget.pose) _motion.forward(from: 0);
  }

  @override
  void dispose() {
    _motion.dispose();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: SizedBox(
        width: widget.width,
        height: widget.width * .6,
        child: FittedBox(
          child: CustomPaint(
            size: const Size(160, 96),
            painter: _PairPainter(widget.pose, _motion, _idle),
          ),
        ),
      ),
    ),
  );
}

class _PairPainter extends CustomPainter {
  _PairPainter(this.pose, this.motion, this.idle)
    : super(repaint: Listenable.merge([motion, idle]));

  final PairPose pose;
  final Animation<double> motion;
  final Animation<double> idle;

  @override
  void paint(Canvas c, Size size) {
    const ink = AppTheme.petrol;
    final t = motion.value;
    // 両端で速度がゼロになる往復。描画領域と操作位置は動かさない。
    final lift = (1 - math.cos(2 * math.pi * t)) / 2;
    final sway = math.sin(2 * math.pi * t) * lift;
    final fill = Paint();
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void stroke(Path path, Color color, double width) => c.drawPath(
      path,
      pen
        ..color = color
        ..strokeWidth = width,
    );
    void line(
      double x,
      double y,
      double dx,
      double dy,
      Color color,
      double width,
    ) => stroke(
      Path()
        ..moveTo(x, y)
        ..relativeLineTo(dx, dy),
      color,
      width,
    );

    /// 持ち物に置いた手。
    void hand(double x, double y, Color color) =>
        c.drawCircle(Offset(x, y), 4.6, fill..color = color);
    void bean(double x, double y, Color color, bool left) {
      c.save();
      final walk = pose == PairPose.walk;
      final phase = ((t - (left ? 0 : .1)) / .9).clamp(0.0, 1.0) * 2 * math.pi;
      final stride = math.cos(phase);
      final swing = math.sin(phase);
      final bounce = walk ? 5 * swing * swing : 0.0;
      // ずっと続くゆれ: ふたりで少しずらして、2 px ほど上下する
      final breathe =
          (1 - math.cos(4 * math.pi * (idle.value + (left ? 0 : .25)))) / 2;
      c.translate(x, y - bounce - 2 * breathe);
      for (final side in [-1, 1]) {
        final foot = side * (walk ? 20 * stride : 12.0);
        final step = math.max(0.0, side * swing);
        stroke(
          Path()
            ..moveTo(side * 10.0, 49)
            ..lineTo(foot, walk ? 65 + bounce - 10 * step : 67)
            ..relativeLineTo(
              walk ? 6 : side * 4.0,
              walk ? -.5 - 4.5 * side * stride : 0,
            ),
          color,
          12,
        );
      }
      // 体の横の小さな手 (体と同じ色)。物を持つ子は、手を持ち物に置く (下)。
      // 歩くときは足と逆に振り、止まっているときはゆれに合わせて少し開く
      final holds = switch (pose) {
        PairPose.map => true,
        PairPose.search || PairPose.camera => left,
        _ => false,
      };
      for (final side in holds ? const <int>[] : const [-1, 1]) {
        if (pose == PairPose.flag && left && side == -1) continue;
        final a = .55 + .12 * breathe - (walk ? .45 * side * stride : 0);
        stroke(
          Path()
            ..moveTo(side * 22.0, 37)
            ..relativeLineTo(side * 12 * math.sin(a), 12 * math.cos(a)),
          color,
          8,
        );
      }
      c.drawPath(
        Path()
          ..moveTo(-29, 35)
          ..cubicTo(-26, 14, -13, -3, 4, 0)
          ..cubicTo(20, 1, 30, 18, 29, 36)
          ..cubicTo(28, 54, 16, 60, -1, 60)
          ..cubicTo(-19, 60, -32, 54, -29, 35),
        fill..color = color,
      );
      // 1 周の終わりに、ふたりで少しずらしてまばたきする
      final close = idle.value - (left ? .9 : .93);
      final blink = close > 0 && close < .04
          ? .15 + .85 * (2 * close / .04 - 1).abs()
          : 1.0;
      final gaze = walk
          ? 10.0
          : left
          ? 6.0
          : -6.0;
      for (final side in [-1, 1]) {
        c.drawOval(
          Rect.fromCenter(
            center: Offset(
              gaze + side * 6 + (walk ? 0 : 3 * sway),
              23 + (pose == PairPose.map ? 1.5 * lift : 0),
            ),
            width: 5.4,
            height: 9 * blink,
          ),
          fill..color = ink,
        );
      }
      c.restore();
    }

    bean(49, 16, AppTheme.mint, true);
    bean(111, 19, AppTheme.pink, false);
    c.save();
    switch (pose) {
      case PairPose.walk:
        line(10, 27, 7, 4, AppTheme.pink, 4);
        line(18, 17, 5, 7, AppTheme.pink, 4);
        line(139, 71, 7, -5, AppTheme.mint, 4);
        line(143, 79, 8, -2, AppTheme.mint, 4);
      case PairPose.map:
        c.translate(80, 70 - 1.5 * lift);
        c.rotate(.055 * sway);
        c.translate(-80, -70);
        final sheet = Path()
          ..moveTo(36, 51)
          ..lineTo(64, 57)
          ..lineTo(94, 50)
          ..lineTo(123, 56)
          ..lineTo(123, 89)
          ..lineTo(94, 83)
          ..lineTo(64, 90)
          ..lineTo(36, 84)
          ..close();
        c.drawPath(sheet, fill..color = Colors.white);
        stroke(sheet, ink, 3);
        line(64, 58, 0, 30, AppTheme.mint, 2);
        line(94, 52, 0, 29, AppTheme.mint, 2);
        stroke(
          Path()
            ..moveTo(44, 75)
            ..lineTo(55, 68)
            ..lineTo(73, 76)
            ..lineTo(104, 65),
          AppTheme.mint,
          4,
        );
        c.drawCircle(const Offset(104, 65), 5, fill..color = AppTheme.pink);
        hand(38, 60, AppTheme.mint);
        hand(121, 63, AppTheme.pink);
      case PairPose.search:
      case PairPose.camera:
        final search = pose == PairPose.search;
        c.translate(search ? 7 * sway : 0, search ? -4 * lift : -18 * lift);
        final y = search ? 42.0 : 61.0;
        final box = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(54, y), width: 48, height: 25),
          const Radius.circular(5),
        );
        c.drawRRect(box, fill..color = Colors.white);
        c.drawRRect(
          box,
          pen
            ..color = ink
            ..strokeWidth = 3,
        );
        if (!search) line(43, y - 15, 12, 0, ink, 5);
        for (final x in search ? [41.0, 67.0] : [54.0]) {
          c.drawCircle(Offset(x, y + 2), 12, fill..color = ink);
          c.drawCircle(
            Offset(x, y + 2),
            8,
            pen
              ..color = Colors.white
              ..strokeWidth = 2,
          );
        }
        line(79, y - 18, 5, -6, AppTheme.pink, 3);
        line(84, y - 13, 7, -3, AppTheme.pink, 3);
        hand(31, y + 3, AppTheme.mint);
        hand(77, y + 3, AppTheme.mint);
      case PairPose.flag:
        c.translate(12, 73);
        c.rotate(.14 * sway);
        c.translate(-12, -73);
        line(12, 73, 12, -68, Colors.white, 4);
        c.drawPath(
          Path()
            ..moveTo(24, 3)
            ..quadraticBezierTo(40, -1, 56, 9)
            ..lineTo(21, 20)
            ..close(),
          fill..color = AppTheme.pink,
        );
        hand(16.5, 50, AppTheme.mint);
      case PairPose.question:
        c.translate(77, 33);
        c.rotate(.18 * sway);
        c.translate(-77, -33);
        c.drawCircle(const Offset(77, 17), 16, fill..color = Colors.white);
        stroke(
          Path()
            ..moveTo(72, 14)
            ..cubicTo(72, 4, 88, 10, 80, 16)
            ..lineTo(77, 19),
          ink,
          3,
        );
        c.drawCircle(const Offset(77, 25), 2, fill..color = ink);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_PairPainter oldDelegate) =>
      pose != oldDelegate.pose || motion != oldDelegate.motion;
}

/// 波の下は透明にして、ライト・ダーク両方の画面の地をそのまま見せる。
/// 押して開いた画面 (詳細・設定の中など) の見出し。タブの見出しと同じ、深い青緑の地の下端を波にする。
/// 戻るボタンの後ろに白い太字の題、右に操作 (と、あればふたり)。
/// 2026-12-11 に、真っ直ぐな見出し (AppBar) からそろえた。写真ビューアは黒の専用の見出しのまま。
class WaveAppBar extends StatelessWidget implements PreferredSizeWidget {
  const WaveAppBar({super.key, this.title, this.actions});

  final Widget? title;
  final List<Widget>? actions;

  /// 波の分だけ、題の行より下に余白を取る (タブの見出しと同じ)。
  static const _wave = 10.0;

  @override
  Size get preferredSize => const Size.fromHeight(TabHeading.height);

  @override
  Widget build(BuildContext context) => WavePanel(
    child: Padding(
      padding: const EdgeInsets.only(bottom: _wave),
      child: AppBar(
        toolbarHeight: TabHeading.height - _wave,
        backgroundColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleSpacing: 4,
        titleTextStyle: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
        title: title,
        actions: actions,
      ),
    ),
  );
}

class WavePanel extends StatelessWidget {
  const WavePanel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: CustomPaint(painter: const _WavePainter(), child: child),
  );
}

class _WavePainter extends CustomPainter {
  const _WavePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final y = size.height - 10;
    canvas.drawPath(
      Path()
        ..lineTo(0, y)
        ..cubicTo(w * .20, y - 21, w * .32, y + 20, w * .53, y + 3)
        ..cubicTo(w * .73, y - 14, w * .80, y + 14, w, y - 2)
        ..lineTo(w, 0)
        ..close(),
      Paint()..color = AppTheme.petrol,
    );
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) => false;
}
