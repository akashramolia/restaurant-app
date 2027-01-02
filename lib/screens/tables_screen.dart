import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../main.dart';
import 'order_screen.dart';
import 'self_orders_screen.dart';
import 'widgets.dart';

class TablesScreen extends StatefulWidget {
  const TablesScreen({super.key});

  @override
  State<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends State<TablesScreen> {
  List<TableInfo> _tables = [];
  bool _loading = true;
  Object? _error;
  int _waiting = 0;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _tables.isEmpty) _load();
    if (_timer == null) {
      _loadWaiting();
      _timer = Timer.periodic(
        const Duration(seconds: 20),
        (_) => _loadWaiting(),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// How many QR / kiosk orders wait for staff. Errors are ignored here.
  Future<void> _loadWaiting() async {
    final r = AppScope.of(context).restaurant;
    if (r != null && !r.has('qr_ordering') && !r.has('kiosk')) {
      if (_waiting != 0) setState(() => _waiting = 0);
      return;
    }
    try {
      final api = AppScope.of(context).api;
      final res = await api.get('/self-orders') as Map<String, dynamic>;
      if (mounted) setState(() => _waiting = (res['data'] as List).length);
    } catch (_) {
      // The banner is a hint only; the tables still work without it.
    }
  }

  Future<void> _openWaiting() async {
    final route = MaterialPageRoute<void>(
      builder: (_) => const SelfOrdersScreen(),
    );
    await Navigator.of(context).push(route);
    _loadWaiting();
    _load();
  }

  Future<void> _load() async {
    try {
      final res =
          await AppScope.of(context).api.get('/tables') as Map<String, dynamic>;
      setState(() {
        _tables = (res['data'] as List)
            .map((e) => TableInfo(e as Map<String, dynamic>))
            .toList();
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(TableInfo t) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => t.occupied
            ? OrderScreen(orderId: t.openOrderId)
            : OrderScreen(newType: 'dine_in', table: t),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppScope.of(context).restaurant?.name ?? 'Tables'),
        actions: [
          IconButton(
            onPressed: _openWaiting,
            tooltip: 'QR & kiosk orders',
            icon: Badge(
              isLabelVisible: _waiting > 0,
              label: Text('$_waiting'),
              child: const Icon(Icons.qr_code),
            ),
          ),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Column(
        children: [
          if (_waiting > 0)
            Material(
              color: Colors.orange.shade50,
              child: InkWell(
                onTap: _openWaiting,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _waiting == 1
                        ? '1 customer order is waiting. Tap to accept.'
                        : '$_waiting customer orders are waiting. Tap to accept.',
                    style: TextStyle(
                      color: Colors.deepOrange.shade800,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          Expanded(child: _grid()),
        ],
      ),
    );
  }

  Widget _grid() {
    return Loader(
      loading: _loading,
      error: _error,
      onRetry: _load,
      child: RefreshIndicator(
        onRefresh: _load,
        child: _tables.isEmpty
            ? ListView(
                children: const [
                  Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'No tables yet. The owner can add them on the web in Settings → Tables.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              )
            : GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 170,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.1,
                ),
                itemCount: _tables.length,
                itemBuilder: (_, i) {
                  final t = _tables[i];
                  final busy = t.occupied;
                  return InkWell(
                    onTap: () => _open(t),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: busy
                            ? Colors.orange.shade50
                            : Colors.green.shade50,
                        border: Border.all(
                          color: busy ? Colors.deepOrange : Colors.green,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.name,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${t.area.isNotEmpty ? '${t.area} · ' : ''}${t.seats} seats',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            busy ? money(t.openAmount) : 'Free',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: busy
                                  ? Colors.deepOrange
                                  : Colors.green.shade800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
