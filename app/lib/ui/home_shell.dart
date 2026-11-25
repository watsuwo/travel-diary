import 'package:material_ui/material_ui.dart';

import 'calendar_tab.dart';
import 'home_tab.dart';
import 'memories_tab.dart';
import 'places_tab.dart';

/// 下部タブ (ホーム・カレンダー・行きたい・思い出)。
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> {
  static const _tabs = [
    (label: 'ホーム', icon: Icons.home_outlined, selected: Icons.home),
    (
      label: 'カレンダー',
      icon: Icons.calendar_month_outlined,
      selected: Icons.calendar_month,
    ),
    (label: '行きたい', icon: Icons.favorite_border, selected: Icons.favorite),
    (
      label: '思い出',
      icon: Icons.photo_library_outlined,
      selected: Icons.photo_library,
    ),
  ];

  var _index = 0;

  /// ほかの画面からタブを切り替える (ホームの「行きたい場所を見る」など)。
  void select(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [HomeTab(), CalendarTab(), PlacesTab(), MemoriesTab()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: select,
        destinations: [
          for (final t in _tabs)
            NavigationDestination(
              icon: Icon(t.icon),
              selectedIcon: Icon(t.selected),
              label: t.label,
            ),
        ],
      ),
    );
  }
}
