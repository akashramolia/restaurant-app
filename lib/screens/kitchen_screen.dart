import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../main.dart';
import 'widgets.dart';

/// Kitchen display: open KOTs, oldest first. Refreshes every 15 seconds.
class KitchenScreen extends StatefulWidget {
  const KitchenScreen({super.key});

  @override
  State<KitchenScreen> createState() => _KitchenScreenState();
}

class _KitchenScreenState extends State<KitchenScreen> {
  List<Kot> _kots = [];
  bool _loading = true;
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
      final res = await AppScope.of(
        context,
      ).api.get('/kitchen/kots') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _kots = (res['data'] as List)
            .map((e) => Kot(e as Map<String, dynamic>))
            .toList();
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _set(String path, String status) async {
    try {
      await AppScope.of(context).api.post(path, {'status': status});
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Color _color(String s) => switch (s) {
    'pending' => Colors.orange,
    'preparing' => Colors.blue,
    'ready' => Colors.green,
    _ => Colors.grey,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kitchen'),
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
          child: _kots.isEmpty
              ? ListView(
                  children: const [
                    Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(
                        'Nothing to cook right now.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                )
              : ListView(
                  padding: const EdgeInsets.all(10),
                  children: [
                    for (final k in _kots)
                      Card(
                        shape: RoundedRectangleBorder(
                          side: BorderSide(color: _color(k.status), width: 2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'KOT #${k.number}',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(k.where),
                                  const Spacer(),
                                  Text(
                                    timeOf(k.createdAt),
                                    style: const TextStyle(
                                      color: Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(),
                              for (final i in k.items)
                                InkWell(
                                  onTap:
                                      i.cancelled ||
                                          i.status == 'ready' ||
                                          i.status == 'served'
                                      ? null
                                      : () => _set(
                                          '/kitchen/items/${i.id}/status',
                                          'ready',
                                        ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    child: Row(
                                      children: [
                                        FoodDot(i.foodType),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${i.quantity} × ${i.name}',
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w600,
                                                  decoration: i.cancelled
                                                      ? TextDecoration
                                                            .lineThrough
                                                      : null,
                                                ),
                                              ),
                                              if (i.notes.isNotEmpty)
                                                Text(
                                                  i.notes,
                                                  style: TextStyle(
                                                    color:
                                                        Colors.brown.shade400,
                                                    fontStyle: FontStyle.italic,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          i.status.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: _color(i.status),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  if (k.status == 'pending')
                                    OutlinedButton(
                                      onPressed: () => _set(
                                        '/kitchen/kots/${k.id}/status',
                                        'preparing',
                                      ),
                                      child: const Text('Start'),
                                    ),
                                  const SizedBox(width: 8),
                                  if (k.status != 'ready')
                                    FilledButton(
                                      onPressed: () => _set(
                                        '/kitchen/kots/${k.id}/status',
                                        'ready',
                                      ),
                                      child: const Text('All ready'),
                                    )
                                  else
                                    FilledButton.tonal(
                                      onPressed: () => _set(
                                        '/kitchen/kots/${k.id}/status',
                                        'served',
                                      ),
                                      child: const Text('Served'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
