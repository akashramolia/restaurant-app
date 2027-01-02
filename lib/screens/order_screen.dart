import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../main.dart';
import 'bill_screen.dart';
import 'menu_picker.dart';
import 'widgets.dart';

/// One order: its items, add more, send to the kitchen, bill. Also starts a new order.
class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key, this.orderId, this.newType, this.table});

  final int? orderId;
  final String? newType;
  final TableInfo? table;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  Order? _order;
  bool _loading = true;
  bool _busy = false;
  Object? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _order == null) {
      if (widget.orderId != null) {
        _load();
      } else {
        _loading = false;
        WidgetsBinding.instance.addPostFrameCallback((_) => _startNew());
      }
    }
  }

  Future<void> _load() async {
    try {
      final res = await AppScope.of(context).api.get(
        '/orders/${_order?.id ?? widget.orderId}',
      ) as Map<String, dynamic>;
      setState(() {
        _order = Order(res['data'] as Map<String, dynamic>);
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _startNew() async {
    final where = widget.table != null
        ? 'Table ${widget.table!.name}'
        : typeLabel(widget.newType ?? 'takeaway');
    final lines = await Navigator.of(context).push<List<CartLine>>(
      MaterialPageRoute(
        builder: (_) =>
            MenuPicker(title: 'New order · $where', actionLabel: 'Place order'),
      ),
    );
    if (!mounted) return;
    if (lines == null || lines.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    await _run(() async {
      final res = await AppScope.of(context).api.post('/orders', {
        'type': widget.newType ?? 'takeaway',
        if (widget.table != null) 'dining_table_id': widget.table!.id,
        'send_to_kitchen': true,
        'items': lines.map((l) => l.toJson()).toList(),
      }) as Map<String, dynamic>;
      setState(() => _order = Order(res['data'] as Map<String, dynamic>));
      if (mounted) showOk(context, 'Order placed and sent to the kitchen');
    });
    if (_order == null && mounted) Navigator.of(context).pop();
  }

  Future<void> _run(Future<void> Function() fn) async {
    setState(() => _busy = true);
    try {
      await fn();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addItems() async {
    final lines = await Navigator.of(context).push<List<CartLine>>(
      MaterialPageRoute(
        builder: (_) => MenuPicker(title: 'Add to ${_order!.label}'),
      ),
    );
    if (lines == null || lines.isEmpty || !mounted) return;
    await _run(() async {
      final res = await AppScope.of(context).api.post(
        '/orders/${_order!.id}/items',
        {
          'send_to_kitchen': true,
          'items': lines.map((l) => l.toJson()).toList(),
        },
      ) as Map<String, dynamic>;
      setState(() => _order = Order(res['data'] as Map<String, dynamic>));
      if (mounted) showOk(context, 'Added and sent to the kitchen');
    });
  }

  Future<void> _sendKot() => _run(() async {
    final res = await AppScope.of(
      context,
    ).api.post('/orders/${_order!.id}/kot') as Map<String, dynamic>;
    setState(() => _order = Order(res['data'] as Map<String, dynamic>));
    if (mounted) showOk(context, 'Sent to the kitchen');
  });

  Future<void> _cancelItem(OrderLine l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Cancel ${l.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Cancel item'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      final res = await AppScope.of(context).api.delete(
        '/orders/${_order!.id}/items/${l.id}',
      ) as Map<String, dynamic>;
      setState(() => _order = Order(res['data'] as Map<String, dynamic>));
    });
  }

  Future<void> _merge() async {
    final api = AppScope.of(context).api;
    List<Order> others = const [];
    await _run(() async {
      final res = await api.get('/orders') as Map<String, dynamic>;
      others = ((res['data'] as List?) ?? [])
          .map((e) => Order(e as Map<String, dynamic>))
          .where((x) => x.id != _order!.id && x.isOpen)
          .toList();
    });
    if (!mounted) return;
    if (others.isEmpty) {
      showError(context, 'There are no other open orders to merge.');
      return;
    }
    final picked = <int>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setLocal) => AlertDialog(
          title: Text('Merge into ${_order!.label}'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Items and KOTs from the orders you pick move here, and '
                    'their tables become free. You then make one bill.',
                  ),
                ),
                for (final x in others)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: picked.contains(x.id),
                    title: Text(x.label),
                    subtitle: Text(money(x.itemTotal)),
                    onChanged: (v) => setLocal(() {
                      if (v == true) {
                        picked.add(x.id);
                      } else {
                        picked.remove(x.id);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: picked.isEmpty ? null : () => Navigator.pop(d, true),
              child: const Text('Merge'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      final res = await api.post('/orders/${_order!.id}/merge', {
        'order_ids': picked.toList(),
      }) as Map<String, dynamic>;
      setState(() => _order = Order(res['data'] as Map<String, dynamic>));
      if (mounted) showOk(context, 'Tables merged');
    });
  }

  Future<void> _move() async {
    final api = AppScope.of(context).api;
    List<TableInfo> free = const [];
    await _run(() async {
      final res = await api.get('/tables') as Map<String, dynamic>;
      free = ((res['data'] as List?) ?? [])
          .map((e) => TableInfo(e as Map<String, dynamic>))
          .where((t) => !t.occupied)
          .toList();
    });
    if (!mounted) return;
    if (free.isEmpty) {
      showError(context, 'There are no free tables right now.');
      return;
    }
    final table = await showDialog<TableInfo>(
      context: context,
      builder: (d) => SimpleDialog(
        title: const Text('Move to which table?'),
        children: [
          for (final t in free)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(d, t),
              child: Text(
                t.area.isEmpty ? t.name : '${t.name} · ${t.area}',
                style: const TextStyle(fontSize: 16),
              ),
            ),
        ],
      ),
    );
    if (table == null || !mounted) return;
    await _run(() async {
      final res = await api.post('/orders/${_order!.id}/move', {
        'dining_table_id': table.id,
      }) as Map<String, dynamic>;
      setState(() => _order = Order(res['data'] as Map<String, dynamic>));
      if (mounted) showOk(context, 'Moved to table ${table.name}');
    });
  }

  Future<void> _bill() async {
    final billed = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => BillScreen(order: _order!)));
    if (billed == true && mounted) Navigator.of(context).pop();
  }

  Color _statusColor(String s) => switch (s) {
    'new' => Colors.grey,
    'pending' => Colors.orange,
    'preparing' => Colors.blue,
    'ready' || 'served' => Colors.green,
    _ => Colors.red,
  };

  String _statusLabel(String s) => switch (s) {
    'new' => 'Not sent',
    'pending' => 'In queue',
    _ => '${s[0].toUpperCase()}${s.substring(1)}',
  };

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user!;
    final o = _order;
    return Scaffold(
      appBar: AppBar(
        title: Text(o?.label ?? 'Order'),
        actions: [
          if (o != null)
            IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
          if (o != null &&
              o.isOpen &&
              user.canTakeOrders &&
              (AppScope.of(context).restaurant?.has('table_merge') ?? true))
            PopupMenuButton<String>(
              enabled: !_busy,
              onSelected: (v) => v == 'merge' ? _merge() : _move(),
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'merge',
                  child: ListTile(
                    leading: Icon(Icons.call_merge),
                    title: Text('Merge tables'),
                  ),
                ),
                if (o.isDineIn)
                  const PopupMenuItem(
                    value: 'move',
                    child: ListTile(
                      leading: Icon(Icons.swap_horiz),
                      title: Text('Move to another table'),
                    ),
                  ),
              ],
            ),
        ],
      ),
      body: Loader(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: o == null
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  children: [
                    for (final l in o.items)
                      ListTile(
                        leading: FoodDot(l.foodType),
                        title: Text(
                          '${l.quantity} × ${l.name}',
                          style: TextStyle(
                            decoration: l.cancelled
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        subtitle: Text(
                          [
                            money(l.price),
                            if (l.notes.isNotEmpty) l.notes,
                          ].join(' · '),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              money(l.amount),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              _statusLabel(l.status),
                              style: TextStyle(
                                fontSize: 12,
                                color: _statusColor(l.status),
                              ),
                            ),
                          ],
                        ),
                        onLongPress:
                            o.isOpen &&
                                !l.cancelled &&
                                (!l.sent || user.canBill)
                            ? () => _cancelItem(l)
                            : null,
                      ),
                    const Divider(),
                    ListTile(
                      title: const Text(
                        'Item total',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      trailing: Text(
                        money(o.itemTotal),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (o.isOpen)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'Long-press an item to cancel it.',
                          style: TextStyle(color: Colors.black54, fontSize: 12),
                        ),
                      ),
                    if (!o.isOpen)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          o.mergedIntoOrderId != null
                              ? 'This order was merged into another table.'
                              : 'This order is ${o.status}.',
                          style: const TextStyle(color: Colors.black54),
                        ),
                      ),
                  ],
                ),
              ),
      ),
      bottomNavigationBar: o == null || !o.isOpen
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _addItems,
                        icon: const Icon(Icons.add),
                        label: const Text('Add items'),
                      ),
                    ),
                    if (o.unsentCount > 0) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: _busy ? null : _sendKot,
                          icon: const Icon(Icons.local_fire_department),
                          label: const Text('Send KOT'),
                        ),
                      ),
                    ],
                    if (user.canBill) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _bill,
                          icon: const Icon(Icons.payments),
                          label: const Text('Bill'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}
