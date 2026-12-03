// 下部タブ (HomeShell) への頼みごと。タブの中や、その上に積んだ画面から、タブを切り替えたり、
// カレンダーでその日を開いたりするときに使う。HomeShell を直接たどらないので、画面どうしが互いを import しない。
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 下部タブの番号。HomeShell の並びと同じ。
abstract final class HomeTabs {
  static const home = 0;
  static const calendar = 1;
  static const places = 2;
  static const memories = 3;
  static const settings = 4;
}

/// 頼みごと。どちらか一方。
sealed class HomeRequest {
  const HomeRequest();
}

/// そのタブにする。
final class SelectTab extends HomeRequest {
  const SelectTab(this.index);
  final int index;
}

/// カレンダーのタブにして、その日を選ぶ。
final class ShowDay extends HomeRequest {
  const ShowDay(this.day);
  final DateTime day;
}

/// HomeShell が聞いていて、届いたら実行して空にする。
final homeRequestProvider = NotifierProvider<HomeRequests, HomeRequest?>(
  HomeRequests.new,
);

class HomeRequests extends Notifier<HomeRequest?> {
  @override
  HomeRequest? build() => null;

  void selectTab(int index) => state = SelectTab(index);

  void showDay(DateTime day) => state = ShowDay(day);

  void clear() => state = null;
}
