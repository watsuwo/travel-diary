// 週末の案の状態 (docs/DESIGN.md の「週末の案」)。読むのは data/weekend_service.dart、出すのは ui/weekend_*.dart。
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/weekend_service.dart';
import '../domain/models.dart';
import '../domain/weekend.dart';
import 'app_controller.dart';

/// ペアの週末の案の設定と、今週末の案。週末の案を使えない版 (Firebase につないでいない)・ペアがないときは null。
/// 読めなかったときはエラーになるが、アプリのほかの部分は止めない (週末の案の画面だけが「読み込めませんでした」を出す)。
/// 週が変わったら (アプリに戻ってきたとき) 読み直す (ui/home_shell.dart)。
final weekendProvider = StreamProvider<WeekendState?>((ref) {
  final service = ref.watch(weekendServiceProvider);
  final pairId = ref.watch(
    appControllerProvider.select((s) => s.value?.pair?.id),
  );
  if (service == null || pairId == null) return Stream.value(null);
  final weekId = ymd(weekendSaturday(ref.read(clockProvider)()));
  return service.watch(pairId: pairId, weekId: weekId);
});

/// ホームの ① (週末の案を受け取る) を「あとで」で閉じた記録の名前 (端末に記録する)。
const weekendIntroHint = 'weekendIntro';
