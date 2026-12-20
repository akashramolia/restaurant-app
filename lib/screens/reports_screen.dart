import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../main.dart';
import 'widgets.dart';

/// Sales summary for a day: totals, payment modes, GST and top items.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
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
      final res = await AppScope.of(context).api.get('/reports/summary', {
        'from': d,
        'to': d,
      }) as Map<String, dynamic>;
      setState(() {
        _data = res['data'] as Map<String, dynamic>;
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

  Widget _tile(String label, String value) => Expanded(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sales report'),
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
        child: d == null
            ? const SizedBox()
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(10),
                  children: [
                    Row(
                      children: [
                        _tile('Net sales', money(d['net_sales'] as String)),
                        _tile('Bills', '${d['bills']}'),
                      ],
                    ),
                    Row(
                      children: [
                        _tile(
                          'Average bill',
                          money(d['average_bill'] as String),
                        ),
                        _tile('GST', money(d['total_tax'] as String)),
                      ],
                    ),
                    Row(
                      children: [
                        _tile('Discount', money(d['discount'] as String)),
                        _tile('Open orders', '${d['open_orders']}'),
                      ],
                    ),
                    const SizedBox(height: 8),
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
                      'GST summary',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    for (final g
                        in (d['gst_breakup'] as List)
                            .cast<Map<String, dynamic>>())
                      ListTile(
                        dense: true,
                        title: Text(
                          'GST ${g['rate']}% · taxable ${money(g['taxable'] as String)}',
                        ),
                        trailing: Text(
                          'CGST ${money(g['cgst'] as String)}\nSGST ${money(g['sgst'] as String)}',
                          textAlign: TextAlign.right,
                        ),
                      ),
                    const Divider(),
                    Text(
                      'Top items',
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
