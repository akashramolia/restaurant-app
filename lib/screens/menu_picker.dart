import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../main.dart';
import 'widgets.dart';

class CartLine {
  CartLine(this.item, {this.qty = 1, this.notes = ''});

  final MenuItem item;
  int qty;
  String notes;

  Map<String, dynamic> toJson() => {
    'menu_item_id': item.id,
    'quantity': qty,
    if (notes.trim().isNotEmpty) 'notes': notes.trim(),
  };
}

/// Pick items from the menu. Returns the chosen lines, or null when cancelled.
class MenuPicker extends StatefulWidget {
  const MenuPicker({
    super.key,
    required this.title,
    this.actionLabel = 'Add to order',
  });

  final String title;
  final String actionLabel;

  @override
  State<MenuPicker> createState() => _MenuPickerState();
}

class _MenuPickerState extends State<MenuPicker> {
  List<MenuCategory> _cats = [];
  final Map<int, CartLine> _cart = {};
  int? _cat;
  String _q = '';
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

  List<MenuItem> get _visible {
    final q = _q.toLowerCase();
    return [
      for (final c in _cats)
        if (_cat == null || c.id == _cat)
          for (final i in c.items)
            if (q.isEmpty ||
                i.name.toLowerCase().contains(q) ||
                i.shortCode.toLowerCase().contains(q))
              i,
    ];
  }

  int get _count => _cart.values.fold(0, (s, l) => s + l.qty);

  void _change(MenuItem i, int d) {
    setState(() {
      final line = _cart[i.id] ?? CartLine(i, qty: 0);
      line.qty += d;
      if (line.qty <= 0) {
        _cart.remove(i.id);
      } else {
        _cart[i.id] = line;
      }
    });
  }

  Future<void> _note(CartLine l) async {
    final c = TextEditingController(text: l.notes);
    final v = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Note for ${l.item.name}'),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'e.g. less spicy, no onion',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, c.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (v != null) setState(() => l.notes = v);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Loader(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search menu',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: ChoiceChip(
                      label: const Text('All'),
                      selected: _cat == null,
                      onSelected: (_) => setState(() => _cat = null),
                    ),
                  ),
                  for (final c in _cats)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: ChoiceChip(
                        label: Text(c.name),
                        selected: _cat == c.id,
                        onSelected: (_) => setState(() => _cat = c.id),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: _visible.length,
                itemBuilder: (_, idx) {
                  final i = _visible[idx];
                  final line = _cart[i.id];
                  return ListTile(
                    enabled: i.isAvailable,
                    leading: FoodDot(i.foodType),
                    title: Text(i.name),
                    subtitle: Text(
                      i.isAvailable
                          ? '${money(i.price)}${line != null && line.notes.isNotEmpty ? ' · ${line.notes}' : ''}'
                          : 'Out of stock',
                    ),
                    onLongPress: line == null ? null : () => _note(line),
                    trailing: !i.isAvailable
                        ? null
                        : line == null
                        ? OutlinedButton(
                            onPressed: () => _change(i, 1),
                            child: const Text('ADD'),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: () => _change(i, -1),
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                              Text(
                                '${line.qty}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              IconButton(
                                onPressed: () => _change(i, 1),
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                            ],
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _cart.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () =>
                      Navigator.pop(context, _cart.values.toList()),
                  icon: const Icon(Icons.check),
                  label: Text(
                    '${widget.actionLabel} ($_count items) · long-press an item to add a note',
                  ),
                ),
              ),
            ),
    );
  }
}
