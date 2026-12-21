import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/inventory_models.dart';
import '../main.dart';
import 'widgets.dart';

/// Inventory for owners and managers: live stock, purchases and the day-end stock report.
/// Recipes are set on the web; every bill takes them out of stock on the server.
class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Inventory'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Stock'),
              Tab(text: 'Purchases'),
              Tab(text: 'Report'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [StockTab(), PurchasesTab(), StockReportTab()],
        ),
      ),
    );
  }
}

/// Opens the purchase form; returns true when a purchase was saved.
Future<bool> openAddPurchase(BuildContext context) async {
  final saved = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => const AddPurchaseScreen()),
  );
  return saved == true;
}

/// Asks for a quantity (and an optional note). Returns null when cancelled.
Future<(String, String)?> askQuantity(
  BuildContext context, {
  required String title,
  required String label,
  required String unit,
  String? help,
  bool allowZero = false,
}) {
  final qty = TextEditingController();
  final note = TextEditingController();
  return showDialog<(String, String)>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (help != null) ...[Text(help), const SizedBox(height: 12)],
          TextField(
            controller: qty,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: label, suffixText: unit),
          ),
          TextField(
            controller: note,
            decoration: const InputDecoration(labelText: 'Note (optional)'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final ok = allowZero
                ? isNonNegativeNumber(qty.text)
                : isPositiveNumber(qty.text);
            if (!ok) {
              showError(d, 'Enter a valid quantity.');
              return;
            }
            Navigator.pop(d, (qty.text.trim(), note.text.trim()));
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

class StockTab extends StatefulWidget {
  const StockTab({super.key});

  @override
  State<StockTab> createState() => _StockTabState();
}

class _StockTabState extends State<StockTab> {
  List<StockItem> _items = [];
  int _lowCount = 0;
  bool _lowOnly = false;
  bool _loading = true;
  Object? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _items.isEmpty) _load();
  }

  Future<void> _load() async {
    try {
      final res =
          await AppScope.of(
                context,
              ).api.get('/inventory/items', {if (_lowOnly) 'low': '1'})
              as Map<String, dynamic>;
      setState(() {
        _items = (res['data'] as List)
            .map((e) => StockItem(e as Map<String, dynamic>))
            .toList();
        _lowCount =
            ((res['meta'] as Map<String, dynamic>?)?['low_count'] as num?)
                ?.toInt() ??
            0;
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _wastage(StockItem i) async {
    final v = await askQuantity(
      context,
      title: 'Wastage of ${i.name}',
      label: 'Quantity wasted',
      unit: i.unit,
    );
    if (v == null || !mounted) return;
    await _post('/inventory/items/${i.id}/wastage', {
      'quantity': v.$1,
      'note': v.$2,
    }, 'Wastage recorded');
  }

  Future<void> _count(StockItem i) async {
    final v = await askQuantity(
      context,
      title: 'Count ${i.name}',
      label: 'Counted stock',
      unit: i.unit,
      help:
          'The app shows ${i.stockLabel}. Enter what you actually have; the difference is recorded.',
      allowZero: true,
    );
    if (v == null || !mounted) return;
    await _post('/inventory/items/${i.id}/count', {
      'counted': v.$1,
      'note': v.$2,
    }, 'Stock updated');
  }

  Future<void> _post(String path, Map<String, dynamic> body, String ok) async {
    try {
      await AppScope.of(context).api.post(path, body);
      if (!mounted) return;
      showOk(context, ok);
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  void _actions(StockItem i) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                i.name,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('In stock: ${i.stockLabel}'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Record wastage'),
              onTap: () {
                Navigator.pop(sheet);
                _wastage(i);
              },
            ),
            ListTile(
              leading: const Icon(Icons.fact_check_outlined),
              title: const Text('Stock count'),
              onTap: () {
                Navigator.pop(sheet);
                _count(i);
              },
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Stock history'),
              onTap: () {
                Navigator.pop(sheet);
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => StockHistoryScreen(item: i)),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'stock-add-purchase',
        onPressed: () async {
          if (await openAddPurchase(context)) _load();
        },
        icon: const Icon(Icons.add_shopping_cart),
        label: const Text('Add purchase'),
      ),
      body: Loader(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Row(
                  children: [
                    FilterChip(
                      label: Text('Low stock ($_lowCount)'),
                      selected: _lowOnly,
                      onSelected: (v) {
                        setState(() => _lowOnly = v);
                        _load();
                      },
                    ),
                  ],
                ),
              ),
              if (_items.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    _lowOnly
                        ? 'Nothing is low on stock.'
                        : 'No raw materials yet. Add them on the web under Inventory, Raw materials.',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final i in _items) ...[
                ListTile(
                  title: Text(i.name),
                  subtitle: Text(
                    [
                      if (i.hasAlert) 'Alert at ${i.lowStockLevel} ${i.unit}',
                      '${money(i.costPrice)} / ${i.unit}',
                    ].join(' · '),
                  ),
                  trailing: Text(
                    i.stockLabel,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: i.isLow || i.isNegative ? Colors.red : null,
                    ),
                  ),
                  onTap: () => _actions(i),
                ),
                const Divider(height: 1),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class StockHistoryScreen extends StatefulWidget {
  const StockHistoryScreen({super.key, required this.item});

  final StockItem item;

  @override
  State<StockHistoryScreen> createState() => _StockHistoryScreenState();
}

class _StockHistoryScreenState extends State<StockHistoryScreen> {
  List<StockMove> _moves = [];
  bool _loading = true;
  Object? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _moves.isEmpty) _load();
  }

  Future<void> _load() async {
    try {
      final res =
          await AppScope.of(
                context,
              ).api.get('/inventory/items/${widget.item.id}/movements')
              as Map<String, dynamic>;
      setState(() {
        _moves = (res['data'] as List)
            .map((e) => StockMove(e as Map<String, dynamic>))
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
    final unit = widget.item.unit;
    return Scaffold(
      appBar: AppBar(title: Text(widget.item.name)),
      body: Loader(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView.separated(
            itemCount: _moves.isEmpty ? 1 : _moves.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) {
              if (_moves.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('No stock changes yet.', textAlign: TextAlign.center),
                );
              }
              final m = _moves[i];
              final at = m.at;
              return ListTile(
                title: Text(m.typeLabel),
                subtitle: Text(
                  [
                    if (at != null) '${dateOf(at.toLocal())} ${timeOf(at)}',
                    if (m.reference.isNotEmpty) m.reference,
                    if (m.note.isNotEmpty) m.note,
                  ].join(' · '),
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${m.signedQuantity} $unit',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: m.isOut ? Colors.red : Colors.green.shade700,
                      ),
                    ),
                    Text(
                      'Left ${m.balanceAfter} $unit',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class PurchasesTab extends StatefulWidget {
  const PurchasesTab({super.key});

  @override
  State<PurchasesTab> createState() => _PurchasesTabState();
}

class _PurchasesTabState extends State<PurchasesTab> {
  List<Purchase> _list = [];
  bool _loading = true;
  Object? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _list.isEmpty) _load();
  }

  Future<void> _load() async {
    try {
      final res =
          await AppScope.of(context).api.get('/inventory/purchases')
              as Map<String, dynamic>;
      setState(() {
        _list = (res['data'] as List)
            .map((e) => Purchase(e as Map<String, dynamic>))
            .toList();
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cancel(Purchase p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Cancel this purchase?'),
        content: Text(
          '${p.itemsLabel}\n\nThese quantities are taken back out of stock.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Cancel purchase'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await AppScope.of(context).api.post('/inventory/purchases/${p.id}/cancel');
      if (!mounted) return;
      showOk(context, 'Purchase cancelled');
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'purchases-add-purchase',
        onPressed: () async {
          if (await openAddPurchase(context)) _load();
        },
        icon: const Icon(Icons.add_shopping_cart),
        label: const Text('Add purchase'),
      ),
      body: Loader(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView.separated(
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: _list.isEmpty ? 1 : _list.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) {
              if (_list.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'No purchases in the last 30 days.',
                    textAlign: TextAlign.center,
                  ),
                );
              }
              final p = _list[i];
              return ListTile(
                title: Text(
                  '${p.date} · ${p.supplier.isEmpty ? 'No supplier' : p.supplier}'
                  '${p.billNumber.isEmpty ? '' : ' · ${p.billNumber}'}',
                ),
                subtitle: Text(p.itemsLabel),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      money(p.total),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        decoration: p.cancelled
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    if (p.cancelled)
                      const Text(
                        'Cancelled',
                        style: TextStyle(color: Colors.red, fontSize: 12),
                      ),
                  ],
                ),
                onLongPress: p.cancelled ? null : () => _cancel(p),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Line {
  int? itemId;
  final qty = TextEditingController();
  final price = TextEditingController();

  void dispose() {
    qty.dispose();
    price.dispose();
  }
}

class AddPurchaseScreen extends StatefulWidget {
  const AddPurchaseScreen({super.key});

  @override
  State<AddPurchaseScreen> createState() => _AddPurchaseScreenState();
}

class _AddPurchaseScreenState extends State<AddPurchaseScreen> {
  List<StockItem> _items = [];
  List<String> _suppliers = [];
  final _lines = <_Line>[_Line()];
  final _bill = TextEditingController();
  TextEditingController? _supplier;
  DateTime _date = DateTime.now();
  bool _loading = true;
  bool _saving = false;
  Object? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _items.isEmpty) _load();
  }

  @override
  void dispose() {
    for (final l in _lines) {
      l.dispose();
    }
    _bill.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final api = AppScope.of(context).api;
      final items = await api.get('/inventory/items') as Map<String, dynamic>;
      final sup = await api.get('/inventory/suppliers') as Map<String, dynamic>;
      setState(() {
        _items = (items['data'] as List)
            .map((e) => StockItem(e as Map<String, dynamic>))
            .toList();
        _suppliers = (sup['data'] as List)
            .map((e) => (e as Map<String, dynamic>)['name'].toString())
            .toList();
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _unitOf(int? id) {
    for (final i in _items) {
      if (i.id == id) return i.unit;
    }
    return '';
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    final lines = <Map<String, dynamic>>[];
    for (final l in _lines) {
      if (l.itemId == null && l.qty.text.trim().isEmpty) continue;
      if (l.itemId == null) {
        showError(context, 'Choose a raw material for each line.');
        return;
      }
      if (!isPositiveNumber(l.qty.text)) {
        showError(context, 'Enter a quantity for each line.');
        return;
      }
      final price = l.price.text.trim();
      if (price.isNotEmpty && !isNonNegativeNumber(price)) {
        showError(context, 'Enter a valid price.');
        return;
      }
      lines.add({
        'inventory_item_id': l.itemId,
        'quantity': l.qty.text.trim(),
        'unit_price': price.isEmpty ? '0' : price,
      });
    }
    if (lines.isEmpty) {
      showError(context, 'Add at least one item.');
      return;
    }
    setState(() => _saving = true);
    try {
      final res =
          await AppScope.of(context).api.post('/inventory/purchases', {
                'purchase_date': dateOf(_date),
                'supplier_name': _supplier?.text.trim() ?? '',
                'bill_number': _bill.text.trim(),
                'items': lines,
              })
              as Map<String, dynamic>;
      if (!mounted) return;
      final total = (res['data'] as Map<String, dynamic>)['total'].toString();
      showOk(context, 'Purchase saved (${money(total)})');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _lineRow(_Line l, int index) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: DropdownButtonFormField<int>(
              initialValue: l.itemId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Raw material',
                isDense: true,
              ),
              items: [
                for (final i in _items)
                  DropdownMenuItem(
                    value: i.id,
                    child: Text(
                      '${i.name} (${i.unit})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => l.itemId = v),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextField(
              controller: l.qty,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Qty',
                suffixText: _unitOf(l.itemId),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextField(
              controller: l.price,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: '₹ / unit',
                isDense: true,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Remove',
            icon: const Icon(Icons.close),
            onPressed: _lines.length == 1
                ? null
                : () => setState(() => _lines.removeAt(index).dispose()),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add purchase')),
      body: Loader(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                const Text('Date'),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text(dateOf(_date)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Autocomplete<String>(
              optionsBuilder: (v) {
                final q = v.text.trim().toLowerCase();
                if (q.isEmpty) return _suppliers;
                return _suppliers.where((s) => s.toLowerCase().contains(q));
              },
              fieldViewBuilder: (context, controller, focus, onSubmit) {
                _supplier = controller;
                return TextField(
                  controller: controller,
                  focusNode: focus,
                  decoration: const InputDecoration(
                    labelText: 'Supplier (optional)',
                    hintText: 'Pick or type a new name',
                  ),
                );
              },
            ),
            TextField(
              controller: _bill,
              decoration: const InputDecoration(
                labelText: 'Supplier bill no. (optional)',
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Items received',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (_items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No raw materials yet. Add them on the web under Inventory, Raw materials.',
                ),
              ),
            for (var i = 0; i < _lines.length; i++) _lineRow(_lines[i], i),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _lines.add(_Line())),
                icon: const Icon(Icons.add),
                label: const Text('Add item'),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving || _items.isEmpty ? null : _save,
              child: Text(_saving ? 'Saving...' : 'Save purchase'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Saving adds these quantities to stock and updates each cost price.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

/// Day-end stock: opening, received, used in sales, wasted, count difference and closing.
class StockReportTab extends StatefulWidget {
  const StockReportTab({super.key});

  @override
  State<StockReportTab> createState() => _StockReportTabState();
}

class _StockReportTabState extends State<StockReportTab> {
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
      final res =
          await AppScope.of(
                context,
              ).api.get('/inventory/report', {'from': d, 'to': d})
              as Map<String, dynamic>;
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
    return Loader(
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
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _pick,
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text(dateOf(_day)),
                    ),
                  ),
                  Row(
                    children: [
                      _tile('Material used', money(d['used_value'] as String)),
                      _tile('Purchases', money(d['purchases_total'] as String)),
                    ],
                  ),
                  Row(
                    children: [
                      _tile(
                        'Closing stock value',
                        money(d['closing_value'] as String),
                      ),
                      _tile('Low on stock', '${d['low_count']}'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final r
                      in (d['rows'] as List).cast<Map<String, dynamic>>())
                    ListTile(
                      dense: true,
                      title: Text('${r['name']} (${r['unit']})'),
                      subtitle: Text(
                        'Opening ${r['opening']} · In ${r['purchased']} · Used ${r['used']}'
                        ' · Wasted ${r['wasted']} · Count ${r['adjusted']}',
                      ),
                      trailing: Text(
                        '${r['closing']} ${r['unit']}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: r['is_low'] == true ? Colors.red : null,
                        ),
                      ),
                    ),
                  if ((d['rows'] as List).isEmpty)
                    const ListTile(title: Text('No raw materials yet.')),
                ],
              ),
            ),
    );
  }
}
