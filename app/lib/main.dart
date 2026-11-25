import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const OdekakeApp());
}

/// おでかけ手帳。下部タブは設計書の 4 つ (ホーム・カレンダー・行きたい・思い出)。
/// 中身はまだない (CI とブランチの運用を先に作るための土台)。
class OdekakeApp extends StatelessWidget {
  const OdekakeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'おでかけ手帳',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE8826B)),
      ),
      home: const HomeShell(),
    );
  }
}

/// 下部タブの切り替え。
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _tabs = [
    (label: 'ホーム', icon: Icons.home_outlined),
    (label: 'カレンダー', icon: Icons.calendar_month_outlined),
    (label: '行きたい', icon: Icons.favorite_border),
    (label: '思い出', icon: Icons.photo_library_outlined),
  ];

  var _index = 0;

  @override
  Widget build(BuildContext context) {
    final tab = _tabs[_index];
    return Scaffold(
      appBar: AppBar(title: Text(tab.label)),
      body: Center(child: Text('${tab.label}（準備中）')),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final t in _tabs)
            NavigationDestination(icon: Icon(t.icon), label: t.label),
        ],
      ),
    );
  }
}
