import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../main.dart';
import 'customers_screen.dart';
import 'inventory_screen.dart';
import 'outlets_screen.dart';
import 'tokens_screen.dart';
import 'widgets.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final u = s.user!;
    bool has(String f) => s.restaurant?.has(f) ?? true;
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        children: [
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text(u.name),
            subtitle: Text(
              '${u.email}\n${s.restaurant?.name ?? ''} · ${u.role}',
            ),
            isThreeLine: true,
          ),
          const Divider(),
          if (u.canManage && has('chain'))
            FutureBuilder<List<Outlet>>(
              future: s.loadOutlets(),
              builder: (context, _) {
                if (!s.canSwitchOutlet) return const SizedBox.shrink();
                return Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.storefront),
                      title: const Text('Switch outlet'),
                      subtitle: Text('Working in ${s.restaurant?.name ?? ''}'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => OutletsScreen(onSwitched: onLogout),
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.bar_chart),
                      title: const Text('Sales of all outlets'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ChainReportScreen(),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          if ((u.canTakeOrders || u.canUseKitchen) && has('token_queue'))
            ListTile(
              leading: const Icon(Icons.confirmation_number_outlined),
              title: const Text('Token queue'),
              subtitle: Text(
                s.restaurant?.tokenEnabled == true
                    ? 'Mark tokens ready and collected'
                    : 'Token numbers are off (turn on in web settings)',
              ),
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const TokensScreen())),
            ),
          if (u.canBill)
            ListTile(
              leading: const Icon(Icons.receipt),
              title: const Text("Today's bills"),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const BillsScreen())),
            ),
          if (u.canManage && has('inventory'))
            ListTile(
              leading: const Icon(Icons.warehouse_outlined),
              title: const Text('Inventory'),
              subtitle: const Text(
                'Stock, purchases, wastage and stock report',
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const InventoryScreen()),
              ),
            ),
          if (u.canBill && has('customers'))
            ListTile(
              leading: const Icon(Icons.people_outline),
              title: const Text('Customers & loyalty points'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CustomersScreen()),
              ),
            ),
          if (u.canManage || u.canUseKitchen)
            ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('Menu stock (in / out of stock)'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const MenuStockScreen()),
              ),
            ),
          const ListTile(
            leading: Icon(Icons.language),
            title: Text('Menu, tables, staff and settings'),
            subtitle: Text(
              'Manage these on the web at aristo.org.in/resturant/app',
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Sign out', style: TextStyle(color: Colors.red)),
            onTap: () async {
              await s.logout();
              onLogout();
            },
          ),
        ],
      ),
    );
  }
}

class BillsScreen extends StatefulWidget {
  const BillsScreen({super.key});

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  List<Invoice> _list = [];
  bool _loading = true;
  Object? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _list.isEmpty) _load();
  }

  Future<void> _load() async {
    try {
      final res = await AppScope.of(
        context,
      ).api.get('/invoices') as Map<String, dynamic>;
      setState(() {
        _list = (res['data'] as List)
            .map((e) => Invoice(e as Map<String, dynamic>))
            .toList();
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Today's bills")),
      body: Loader(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView.separated(
            itemCount: _list.isEmpty ? 1 : _list.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) {
              if (_list.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'No bills yet today.',
                    textAlign: TextAlign.center,
                  ),
                );
              }
              final b = _list[i];
              return ListTile(
                title: Text(b.number),
                subtitle: Text(
                  '${timeOf(b.date)} · ${b.paidBy}${b.status == 'cancelled' ? ' · CANCELLED' : ''}',
                ),
                trailing: Text(
                  money(b.grandTotal),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onTap: () => launchUrl(
                  Uri.parse(b.printUrl),
                  mode: LaunchMode.externalApplication,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class MenuStockScreen extends StatefulWidget {
  const MenuStockScreen({super.key});

  @override
  State<MenuStockScreen> createState() => _MenuStockScreenState();
}

class _MenuStockScreenState extends State<MenuStockScreen> {
  List<MenuCategory> _cats = [];
  bool _loading = true;
  Object? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _cats.isEmpty) _load();
  }

  Future<void> _load() async {
    try {
      final res =
          await AppScope.of(context).api.get('/menu') as Map<String, dynamic>;
      setState(() {
        _cats = (res['data'] as List)
            .map((e) => MenuCategory(e as Map<String, dynamic>))
            .toList();
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggle(MenuItem i, bool v) async {
    try {
      await AppScope.of(context).api
          .patch('/menu/items/${i.id}/availability', {'is_available': v});
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Menu stock')),
      body: Loader(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: ListView(
          children: [
            for (final c in _cats) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  c.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              for (final i in c.items)
                SwitchListTile(
                  secondary: FoodDot(i.foodType),
                  title: Text(i.name),
                  subtitle: Text(money(i.price)),
                  value: i.isAvailable,
                  onChanged: (v) => _toggle(i, v),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
