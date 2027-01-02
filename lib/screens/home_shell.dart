import 'package:material_ui/material_ui.dart';

import '../main.dart';
import 'kitchen_screen.dart';
import 'more_screen.dart';
import 'orders_screen.dart';
import 'reports_screen.dart';
import 'tables_screen.dart';

/// Bottom tabs, depending on the staff role.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final user = s.user!;
    final r = s.restaurant;
    final tabs = <(String, IconData, Widget)>[
      if (user.canTakeOrders)
        ('Tables', Icons.table_restaurant, const TablesScreen()),
      if (user.canTakeOrders)
        ('Orders', Icons.receipt_long, const OrdersScreen()),
      if (user.canUseKitchen && (r?.has('kitchen') ?? true))
        ('Kitchen', Icons.soup_kitchen, const KitchenScreen()),
      if (user.canBill && (r?.has('reports') ?? true))
        ('Reports', Icons.bar_chart, const ReportsScreen()),
      ('More', Icons.more_horiz, MoreScreen(onLogout: widget.onLogout)),
    ];
    final i = _index.clamp(0, tabs.length - 1);
    return Scaffold(
      body: IndexedStack(index: i, children: [for (final t in tabs) t.$3]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: i,
        onDestinationSelected: (v) => setState(() => _index = v),
        destinations: [
          for (final t in tabs)
            NavigationDestination(icon: Icon(t.$2), label: t.$1),
        ],
      ),
    );
  }
}
