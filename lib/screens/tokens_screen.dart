import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/models.dart';
import '../main.dart';
import 'widgets.dart';

/// Token queue for counter staff: preparing and ready tokens. Refreshes every 10 seconds.
class TokensScreen extends StatefulWidget {
  const TokensScreen({super.key});

  @override
  State<TokensScreen> createState() => _TokensScreenState();
}

class _TokensScreenState extends State<TokensScreen> {
  List<TokenEntry> _preparing = [];
  List<TokenEntry> _ready = [];
  bool _enabled = true;
  String _displayUrl = '';
  bool _loading = true;
  bool _busy = false;
  Object? _error;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timer == null) {
      _load();
      _timer = Timer.periodic(const Duration(seconds: 10), (_) => _load());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res =
          await AppScope.of(context).api.get('/tokens') as Map<String, dynamic>;
      if (!mounted) return;
      List<TokenEntry> list(String key) => ((res[key] as List?) ?? [])
          .map((e) => TokenEntry(e as Map<String, dynamic>))
          .toList();
      setState(() {
        _enabled = res['enabled'] == true;
        _displayUrl = res['display_url']?.toString() ?? '';
        _preparing = list('preparing');
        _ready = list('ready');
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _set(TokenEntry t, String status) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await AppScope.of(context).api
          .post('/orders/${t.orderId}/token', {'status': status});
      if (mounted) showOk(context, 'Token ${t.tokenNumber} marked $status');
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
        title: const Text('Token queue'),
        actions: [
          if (_displayUrl.isNotEmpty)
            IconButton(
              tooltip: 'Open customer screen',
              icon: const Icon(Icons.tv),
              onPressed: () => launchUrl(
                Uri.parse(_displayUrl),
                mode: LaunchMode.externalApplication,
              ),
            ),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Loader(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (!_enabled)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Token numbers are switched off. The owner or a manager '
                      'can turn them on on the web, in Settings > Restaurant & bill.',
                    ),
                  ),
                ),
              _section('Preparing', _preparing, Colors.orange, (t) {
                return FilledButton(
                  onPressed: _busy ? null : () => _set(t, 'ready'),
                  child: const Text('Ready'),
                );
              }),
              const SizedBox(height: 16),
              _section('Ready to collect', _ready, Colors.green, (t) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: _busy ? null : () => _set(t, 'preparing'),
                      child: const Text('Undo'),
                    ),
                    FilledButton(
                      onPressed: _busy ? null : () => _set(t, 'collected'),
                      child: const Text('Collected'),
                    ),
                  ],
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(
    String title,
    List<TokenEntry> list,
    Color color,
    Widget Function(TokenEntry) action,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$title (${list.length})',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 6),
        if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('No tokens.'),
          ),
        for (final t in list)
          Card(
            shape: RoundedRectangleBorder(
              side: BorderSide(color: color, width: 2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ListTile(
              leading: Text(
                '${t.tokenNumber}',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              title: Text(
                'Order #${t.orderNumber}'
                '${t.customerName.isNotEmpty ? ' · ${t.customerName}' : ''}',
              ),
              subtitle: Text(_minutes(t)),
              trailing: action(t),
            ),
          ),
      ],
    );
  }

  String _minutes(TokenEntry t) {
    final from = t.status == 'ready' ? t.readyAt : t.createdAt;
    if (from == null) return '';
    final m = DateTime.now().difference(from.toLocal()).inMinutes;
    return t.status == 'ready' ? 'Ready $m min ago' : 'Waiting $m min';
  }
}
