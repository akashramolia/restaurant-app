import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../main.dart';
import 'order_screen.dart';
import 'widgets.dart';

/// Open orders, plus today's billed orders. Start takeaway and delivery orders here.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  String _status = 'open';
  List<Order> _orders = [];
  bool _loading = true;
  Object? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _orders.isEmpty) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = _orders.isEmpty);
    try {
      final res = await AppScope.of(
        context,
      ).api.get('/orders', {'status': _status}) as Map<String, dynamic>;
      setState(() {
        _orders = (res['data'] as List)
            .map((e) => Order(e as Map<String, dynamic>))
            .toList();
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _new(String type) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => OrderScreen(newType: type)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Orders'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'open', label: Text('Open')),
                ButtonSegment(value: 'billed', label: Text('Billed today')),
              ],
              selected: {_status},
              onSelectionChanged: (s) {
                setState(() {
                  _status = s.first;
                  _orders = [];
                });
                _load();
              },
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          builder: (c) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.shopping_bag),
                  title: const Text('Takeaway order'),
                  onTap: () {
                    Navigator.pop(c);
                    _new('takeaway');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.delivery_dining),
                  title: const Text('Delivery order'),
                  onTap: () {
                    Navigator.pop(c);
                    _new('delivery');
                  },
                ),
              ],
            ),
          ),
        ),
        icon: const Icon(Icons.add),
        label: const Text('New order'),
      ),
      body: Loader(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: RefreshIndicator(
          onRefresh: _load,
          child: _orders.isEmpty
              ? ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        _status == 'open'
                            ? 'No open orders.'
                            : 'No billed orders today.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 90),
                  itemCount: _orders.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final o = _orders[i];
                    return ListTile(
                      title: Text(
                        o.label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${o.itemCount} items${o.customerName.isNotEmpty ? ' · ${o.customerName}' : ''}'
                        '${o.unsentCount > 0 ? ' · ${o.unsentCount} not sent' : ''}',
                      ),
                      trailing: Text(
                        money(o.itemTotal),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => OrderScreen(orderId: o.id),
                          ),
                        );
                        _load();
                      },
                    );
                  },
                ),
        ),
      ),
    );
  }
}
