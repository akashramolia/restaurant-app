import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../main.dart';
import 'widgets.dart';

/// Customer orders from table QR codes and the kiosk. Refreshes every 15 seconds.
class SelfOrdersScreen extends StatefulWidget {
  const SelfOrdersScreen({super.key});

  @override
  State<SelfOrdersScreen> createState() => _SelfOrdersScreenState();
}

class _SelfOrdersScreenState extends State<SelfOrdersScreen> {
  List<SelfOrder> _orders = [];
  bool _loading = true;
  bool _busy = false;
  Object? _error;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timer == null) {
      _load();
      _timer = Timer.periodic(const Duration(seconds: 15), (_) => _load());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final api = AppScope.of(context).api;
      final res = await api.get('/self-orders') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _orders = (res['data'] as List)
            .map((e) => SelfOrder(e as Map<String, dynamic>))
            .toList();
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _accept(SelfOrder o, bool sendToKitchen) async {
    await _act(
      '/self-orders/${o.id}/accept',
      {'send_to_kitchen': sendToKitchen},
      sendToKitchen ? '${o.code} sent to the kitchen' : '${o.code} accepted',
    );
  }

  Future<void> _reject(SelfOrder o) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reject ${o.code}?'),
        content: const Text('The customer will be asked to talk to the staff.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _act('/self-orders/${o.id}/reject', {}, '${o.code} rejected');
    }
  }

  Future<void> _act(String path, Map<String, dynamic> body, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await AppScope.of(context).api.post(path, body);
      if (mounted) showOk(context, done);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('QR & kiosk orders'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Loader(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: RefreshIndicator(
          onRefresh: _load,
          child: _orders.isEmpty
              ? ListView(
                  children: const [
                    Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(
                        'No customer orders waiting.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                )
              : ListView(
                  padding: const EdgeInsets.all(10),
                  children: [for (final o in _orders) _card(o)],
                ),
        ),
      ),
    );
  }

  Widget _card(SelfOrder o) {
    return Card(
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Colors.orange, width: 2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    o.label,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  timeOf(o.createdAt),
                  style: const TextStyle(color: Colors.black54),
                ),
              ],
            ),
            const Divider(),
            for (final i in o.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    FoodDot('${i['food_type'] ?? ''}'),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${i['quantity']} × ${i['name']}'
                        '${i['notes'] != null ? ' (${i['notes']})' : ''}',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ],
                ),
              ),
            if (o.notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Note: ${o.notes}',
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
              ),
            if (o.customerPhone.isNotEmpty) Text('Phone: ${o.customerPhone}'),
            const SizedBox(height: 6),
            Text(
              '${money(o.total)} at menu prices',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: _busy ? null : () => _accept(o, true),
                  child: const Text('Accept & send to kitchen'),
                ),
                OutlinedButton(
                  onPressed: _busy ? null : () => _accept(o, false),
                  child: const Text('Accept only'),
                ),
                TextButton(
                  onPressed: _busy ? null : () => _reject(o),
                  child: const Text('Reject'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
