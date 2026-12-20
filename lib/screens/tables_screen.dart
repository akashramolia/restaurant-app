import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../main.dart';
import 'order_screen.dart';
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _tables.isEmpty) _load();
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
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Loader(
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
      ),
    );
  }
}
