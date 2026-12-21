import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../main.dart';
import 'widgets.dart';

/// Customers with visits, spend and loyalty points. Search by name or mobile.
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _search = TextEditingController();
  List<Customer> _list = [];
  bool _loading = true;
  Object? _error;
  Timer? _debounce;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _list.isEmpty) _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final q = _search.text.trim();
      final res = await AppScope.of(context).api.get('/customers', {
        if (q.isNotEmpty) 'search': q,
      }) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _list = (res['data'] as List)
            .map((e) => Customer(e as Map<String, dynamic>))
            .toList();
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Customers')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              controller: _search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Name or mobile',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: (_) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 400), _load);
              },
            ),
          ),
          Expanded(
            child: Loader(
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
                          'Customers appear here once a bill has their mobile number.',
                          textAlign: TextAlign.center,
                        ),
                      );
                    }
                    final c = _list[i];
                    return ListTile(
                      title: Text(c.displayName),
                      subtitle: Text(
                        '${c.phone} · ${c.visits} visits · ${money(c.totalSpent)}',
                      ),
                      trailing: Text(
                        '${c.points} pts',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => CustomerScreen(id: c.id),
                          ),
                        );
                        _load();
                      },
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CustomerScreen extends StatefulWidget {
  const CustomerScreen({super.key, required this.id});

  final int id;

  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> {
  Customer? _c;
  bool _loading = true;
  Object? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _c == null) _load();
  }

  Future<void> _load() async {
    try {
      final res = await AppScope.of(
        context,
      ).api.get('/customers/${widget.id}') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _c = Customer(res['data'] as Map<String, dynamic>);
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setOptIn(bool v) async {
    try {
      await AppScope.of(context).api
          .patch('/customers/${widget.id}', {'sms_opt_in': v});
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      appBar: AppBar(title: Text(c?.displayName ?? 'Customer')),
      body: Loader(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: c == null
            ? const SizedBox()
            : ListView(
                children: [
                  ListTile(
                    leading: const Icon(Icons.phone),
                    title: Text(c.phone),
                    subtitle: Text(
                      '${c.visits} visits · ${money(c.totalSpent)} spent'
                      '${c.lastVisit != null ? ' · last ${dateOf(c.lastVisit!)}' : ''}',
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.card_giftcard),
                    title: Text('${c.points} loyalty points'),
                    subtitle: Text(
                      c.canRedeem
                          ? 'Can pay up to ${money(c.redeemableValue)}'
                          : 'Not enough to use yet',
                    ),
                  ),
                  if (c.notes.isNotEmpty)
                    ListTile(
                      leading: const Icon(Icons.notes),
                      title: Text(c.notes),
                    ),
                  SwitchListTile(
                    secondary: const Icon(Icons.sms_outlined),
                    title: const Text('Agrees to offers by SMS'),
                    value: c.smsOptIn,
                    onChanged: _setOptIn,
                  ),
                  const Divider(),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Text('Points history'),
                  ),
                  if (c.history.isEmpty)
                    const ListTile(title: Text('No points yet.')),
                  for (final h in c.history)
                    ListTile(
                      dense: true,
                      title: Text(h['note']?.toString() ?? ''),
                      subtitle: Text(
                        h['date'] == null
                            ? ''
                            : dateOf(DateTime.parse(h['date'] as String)),
                      ),
                      trailing: Text(
                        '${(h['points'] as num) > 0 ? '+' : ''}${h['points']}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: (h['points'] as num) >= 0
                              ? Colors.green.shade700
                              : Colors.red.shade700,
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
