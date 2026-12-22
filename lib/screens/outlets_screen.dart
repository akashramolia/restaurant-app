import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../main.dart';
import 'widgets.dart';

/// Chain owners: pick the outlet to work in.
class OutletsScreen extends StatefulWidget {
  const OutletsScreen({super.key, required this.onSwitched});

  final VoidCallback onSwitched;

  @override
  State<OutletsScreen> createState() => _OutletsScreenState();
}

class _OutletsScreenState extends State<OutletsScreen> {
  List<Outlet> _list = [];
  bool _loading = true;
  bool _busy = false;
  Object? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _list.isEmpty) _load();
  }

  Future<void> _load() async {
    try {
      final list = await AppScope.of(context).loadOutlets(refresh: true);
      setState(() {
        _list = list;
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _switch(Outlet o) async {
    if (o.isCurrent || _busy) return;
    setState(() => _busy = true);
    try {
      await AppScope.of(context).switchOutlet(o);
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      widget.onSwitched();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _subtitle(Outlet o) {
    final parts = [o.city, if (o.isHome) 'Your outlet'];
    return parts.where((x) => x.isNotEmpty).join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Switch outlet')),
      body: Loader(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: ListView(
          children: [
            for (final o in _list)
              ListTile(
                leading: const Icon(Icons.storefront),
                title: Text(o.name),
                subtitle: Text(_subtitle(o)),
                trailing: o.isCurrent
                    ? const Icon(Icons.check_circle, color: Colors.green)
                    : null,
                onTap: _busy ? null : () => _switch(o),
              ),
          ],
        ),
      ),
    );
  }
}

/// Chain owners: sales of every outlet side by side, with chain totals.
class ChainReportScreen extends StatefulWidget {
  const ChainReportScreen({super.key});

  @override
  State<ChainReportScreen> createState() => _ChainReportScreenState();
}

class _ChainReportScreenState extends State<ChainReportScreen> {
  DateTime _day = DateTime.now();
  Map<String, dynamic>? _data;
  bool _loading = true;
  Object? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _data == null) _load();
  }

  Future<void> _load() async {
    try {
      final d = dateOf(_day);
      final api = AppScope.of(context).api;
      final res = await api.get('/chain/reports/summary', {'from': d, 'to': d});
      final map = res as Map<String, dynamic>;
      setState(() {
        _data = map['data'] as Map<String, dynamic>;
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pick() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
    );
    if (d != null) {
      setState(() => _day = d);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final totals = d == null ? null : d['totals'] as Map<String, dynamic>;
    return Scaffold(
      appBar: AppBar(
        title: const Text('All outlets'),
        actions: [
          TextButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.calendar_today, size: 18),
            label: Text(dateOf(_day)),
          ),
        ],
      ),
      body: Loader(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: d == null || totals == null
            ? const SizedBox()
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(10),
                  children: [
                    Card(
                      child: ListTile(
                        title: const Text('Net sales, all outlets'),
                        subtitle: Text(
                          '${totals['bills']} bills · average ${money(totals['average_bill'] as String)}',
                        ),
                        trailing: Text(
                          money(totals['net_sales'] as String),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'By outlet',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    for (final o
                        in (d['outlets'] as List).cast<Map<String, dynamic>>())
                      ListTile(
                        dense: true,
                        title: Text(o['outlet'] as String),
                        subtitle: Text(
                          '${o['bills']} bills · ${o['open_orders']} open orders',
                        ),
                        trailing: Text(money(o['net_sales'] as String)),
                      ),
                    const Divider(),
                    Text(
                      'Payment modes',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    for (final m
                        in (d['payment_modes'] as List)
                            .cast<Map<String, dynamic>>())
                      ListTile(
                        dense: true,
                        title: Text((m['mode'] as String).toUpperCase()),
                        subtitle: Text('${m['count']} payments'),
                        trailing: Text(money(m['amount'] as String)),
                      ),
                    if ((d['payment_modes'] as List).isEmpty)
                      const ListTile(
                        dense: true,
                        title: Text('No bills on this day.'),
                      ),
                    const Divider(),
                    Text(
                      'Best sellers',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    for (final i
                        in (d['top_items'] as List)
                            .cast<Map<String, dynamic>>())
                      ListTile(
                        dense: true,
                        title: Text(i['name'] as String),
                        subtitle: Text('Qty ${i['quantity']}'),
                        trailing: Text(money(i['amount'] as String)),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}
