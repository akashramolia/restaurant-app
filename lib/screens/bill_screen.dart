import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../main.dart';
import 'widgets.dart';

/// Discount, service charge, payment mode, then the GST bill.
class BillScreen extends StatefulWidget {
  const BillScreen({super.key, required this.order});

  final Order order;

  @override
  State<BillScreen> createState() => _BillScreenState();
}

class _BillScreenState extends State<BillScreen> {
  String _discountType = 'none';
  final _discount = TextEditingController();
  final _customer = TextEditingController();
  final _phone = TextEditingController();
  bool _service = true;
  String _mode = 'cash';
  bool _split = false;
  final Map<String, TextEditingController> _splitAmounts = {
    'cash': TextEditingController(),
    'upi': TextEditingController(),
    'card': TextEditingController(),
  };
  Map<String, dynamic>? _preview;
  Object? _previewError;
  bool _busy = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _customer.text = widget.order.customerName;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_preview == null && _previewError == null) {
      _service = AppScope.of(context).restaurant?.hasServiceCharge ?? false;
      _loadPreview();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Map<String, dynamic> get _options => {
    if (_discountType != 'none') 'discount_type': _discountType,
    if (_discountType != 'none')
      'discount_value': num.tryParse(_discount.text) ?? 0,
    'service_charge': _service,
  };

  void _changed() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _loadPreview);
  }

  Future<void> _loadPreview() async {
    try {
      final res = await AppScope.of(context).api.post(
        '/orders/${widget.order.id}/preview-bill',
        _options,
      ) as Map<String, dynamic>;
      setState(() {
        _preview = res['data'] as Map<String, dynamic>;
        _previewError = null;
      });
    } catch (e) {
      setState(() => _previewError = e);
    }
  }

  Future<void> _generate() async {
    final payments = _split
        ? [
            for (final e in _splitAmounts.entries)
              if ((num.tryParse(e.value.text) ?? 0) > 0)
                {'mode': e.key, 'amount': num.parse(e.value.text)},
          ]
        : [
            {'mode': _mode},
          ];
    if (payments.isEmpty) {
      showError(context, 'Enter the split amounts.');
      return;
    }
    setState(() => _busy = true);
    try {
      final res = await AppScope.of(context).api.post(
        '/orders/${widget.order.id}/bill',
        {
          ..._options,
          if (_customer.text.trim().isNotEmpty)
            'customer_name': _customer.text.trim(),
          if (_phone.text.trim().isNotEmpty)
            'customer_phone': _phone.text.trim(),
          'payments': payments,
        },
      ) as Map<String, dynamic>;
      final inv = Invoice(res['data'] as Map<String, dynamic>);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (d) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: Colors.green, size: 48),
          title: Text('Bill ${inv.number}'),
          content: Text('${money(inv.grandTotal)} paid by ${inv.paidBy}'),
          actions: [
            TextButton(
              onPressed: () => launchUrl(
                Uri.parse(inv.printUrl),
                mode: LaunchMode.externalApplication,
              ),
              child: const Text('Print / share bill'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(d),
              child: const Text('Done'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _row(String label, String value, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontWeight: bold ? FontWeight.bold : null),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: bold ? FontWeight.bold : null,
            fontSize: bold ? 18 : null,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final r = AppScope.of(context).restaurant;
    final p = _preview;
    return Scaffold(
      appBar: AppBar(title: Text('Bill · ${widget.order.label}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: p == null
                  ? (_previewError != null
                        ? Text(
                            _previewError.toString(),
                            style: const TextStyle(color: Colors.red),
                          )
                        : const Center(child: CircularProgressIndicator()))
                  : Column(
                      children: [
                        _row('Item total', money(p['item_total'] as String)),
                        if ((num.tryParse(p['discount_amount'] as String) ??
                                0) >
                            0)
                          _row(
                            'Discount',
                            '-${money(p['discount_amount'] as String)}',
                          ),
                        if ((num.tryParse(p['service_charge'] as String) ?? 0) >
                            0)
                          _row(
                            'Service charge',
                            money(p['service_charge'] as String),
                          ),
                        _row(
                          'Taxable value',
                          money(p['taxable_value'] as String),
                        ),
                        _row('CGST', money(p['cgst'] as String)),
                        _row('SGST', money(p['sgst'] as String)),
                        if ((num.tryParse(p['round_off'] as String) ?? 0) != 0)
                          _row('Round off', money(p['round_off'] as String)),
                        const Divider(),
                        _row(
                          'Total to pay',
                          money(p['grand_total'] as String),
                          bold: true,
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Text('Discount', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          Row(
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'none', label: Text('None')),
                  ButtonSegment(value: 'percent', label: Text('%')),
                  ButtonSegment(value: 'amount', label: Text('₹')),
                ],
                selected: {_discountType},
                onSelectionChanged: (s) {
                  setState(() => _discountType = s.first);
                  _changed();
                },
              ),
              const SizedBox(width: 12),
              if (_discountType != 'none')
                Expanded(
                  child: TextField(
                    controller: _discount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      border: const OutlineInputBorder(),
                      hintText: _discountType == 'percent'
                          ? 'e.g. 10'
                          : 'e.g. 50',
                    ),
                    onChanged: (_) => _changed(),
                  ),
                ),
            ],
          ),
          if (r?.hasServiceCharge ?? false)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Service charge (${r!.serviceChargePercent}%)'),
              value: _service,
              onChanged: (v) {
                setState(() => _service = v);
                _changed();
              },
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _customer,
                  decoration: const InputDecoration(
                    labelText: 'Customer name',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Mobile',
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text('Payment', style: Theme.of(context).textTheme.titleSmall),
              const Spacer(),
              const Text('Split'),
              Switch(
                value: _split,
                onChanged: (v) => setState(() => _split = v),
              ),
            ],
          ),
          if (!_split)
            Wrap(
              spacing: 8,
              children: [
                for (final m in const [
                  ('cash', 'Cash', Icons.payments),
                  ('upi', 'UPI', Icons.qr_code),
                  ('card', 'Card', Icons.credit_card),
                ])
                  ChoiceChip(
                    avatar: Icon(m.$3, size: 18),
                    label: Text(m.$2),
                    selected: _mode == m.$1,
                    onSelected: (_) => setState(() => _mode = m.$1),
                  ),
              ],
            )
          else
            Row(
              children: [
                for (final e in _splitAmounts.entries)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: TextField(
                        controller: e.value,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: e.key.toUpperCase(),
                          isDense: true,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              backgroundColor: Colors.green.shade700,
            ),
            onPressed: _busy || p == null ? null : _generate,
            icon: const Icon(Icons.receipt_long),
            label: Text(
              p == null
                  ? 'Generate bill'
                  : 'Generate bill · ${money(p['grand_total'] as String)}',
            ),
          ),
        ),
      ),
    );
  }
}
