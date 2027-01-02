import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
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
  final _couponCtl = TextEditingController();
  String? _coupon;
  String? _couponError;
  List<Coupon> _coupons = const [];
  Map<String, dynamic>? _preview;
  Object? _previewError;
  bool _busy = false;
  Timer? _debounce;
  Timer? _lookupDebounce;
  Customer? _cust;
  bool _custNew = false;
  bool _usePoints = false;
  final _pointsAmount = TextEditingController();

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
      _loadCoupons();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _lookupDebounce?.cancel();
    super.dispose();
  }

  Map<String, dynamic> get _options => {
    if (_discountType != 'none') 'discount_type': _discountType,
    if (_discountType != 'none')
      'discount_value': num.tryParse(_discount.text) ?? 0,
    'service_charge': _service,
    if (_coupon != null) 'coupon_code': _coupon,
  };

  bool _has(String feature) =>
      AppScope.of(context).restaurant?.has(feature) ?? true;

  Future<void> _loadCoupons() async {
    if (!_has('coupons')) return;
    try {
      final res = await AppScope.of(
        context,
      ).api.get('/coupons') as Map<String, dynamic>;
      final list = ((res['data'] as List?) ?? [])
          .map((e) => Coupon(e as Map<String, dynamic>))
          .toList();
      if (mounted) setState(() => _coupons = list);
    } catch (_) {
      // Coupons are optional; the code can still be typed in.
    }
  }

  Future<void> _applyCoupon(String raw) async {
    final code = raw.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    if (code.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final res = await AppScope.of(context).api.post(
        '/orders/${widget.order.id}/preview-bill',
        {..._options, 'coupon_code': code},
      ) as Map<String, dynamic>;
      setState(() {
        _coupon = code;
        _couponCtl.text = code;
        _couponError = null;
        _preview = res['data'] as Map<String, dynamic>;
        _previewError = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if ((e.code ?? '').startsWith('COUPON_')) {
        setState(() => _couponError = e.message);
      } else {
        showError(context, e);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _removeCoupon() {
    setState(() {
      _coupon = null;
      _couponError = null;
      _couponCtl.clear();
    });
    _loadPreview();
  }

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
    } on ApiException catch (e) {
      if (_coupon != null && (e.code ?? '').startsWith('COUPON_')) {
        // The coupon stopped applying (for example it was used up): drop it.
        setState(() {
          _coupon = null;
          _couponError = e.message;
        });
        return _loadPreview();
      }
      setState(() => _previewError = e);
    } catch (e) {
      setState(() => _previewError = e);
    }
  }

  /// 10 digits of an Indian mobile number, or null.
  static String? _mobile(String v) {
    var d = v.replaceAll(RegExp(r'\D'), '');
    if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
    if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
    return RegExp(r'^[6-9]\d{9}$').hasMatch(d) ? d : null;
  }

  void _phoneChanged(String v) {
    _lookupDebounce?.cancel();
    final phone = _has('customers') ? _mobile(v) : null;
    if (phone == null) {
      if (_cust != null || _custNew) {
        setState(() {
          _cust = null;
          _custNew = false;
          _usePoints = false;
        });
      }
      return;
    }
    _lookupDebounce = Timer(
      const Duration(milliseconds: 400),
      () => _lookup(phone),
    );
  }

  Future<void> _lookup(String phone) async {
    try {
      final res = await AppScope.of(
        context,
      ).api.get('/customers/lookup', {'phone': phone}) as Map<String, dynamic>;
      final c = Customer(res['data'] as Map<String, dynamic>);
      if (!mounted || _mobile(_phone.text) != phone) return;
      setState(() {
        _cust = c;
        _custNew = false;
        _usePoints = false;
        if (_customer.text.trim().isEmpty && c.name.isNotEmpty) {
          _customer.text = c.name;
        }
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _cust = null;
        _custNew = e.status == 404;
        _usePoints = false;
      });
    } catch (_) {}
  }

  void _togglePoints(bool on) {
    final c = _cust;
    final grand = toPaise((_preview?['grand_total'] as String?) ?? '') ?? 0;
    final max = toPaise(c?.redeemableValue ?? '') ?? 0;
    setState(() {
      _usePoints = on;
      if (on) _pointsAmount.text = fromPaise(max < grand ? max : grand);
    });
  }

  Future<void> _generate() async {
    final grand = toPaise((_preview?['grand_total'] as String?) ?? '') ?? 0;
    final pointsPaise = _usePoints
        ? (toPaise(_pointsAmount.text.trim()) ?? -1)
        : 0;
    if (pointsPaise < 0 || pointsPaise > grand) {
      showError(context, 'Enter a points amount up to the bill total.');
      return;
    }
    if (pointsPaise > (toPaise(_cust?.redeemableValue ?? '') ?? 0)) {
      showError(context, 'The customer does not have enough points.');
      return;
    }
    final rest = grand - pointsPaise;
    final payments = <Map<String, dynamic>>[];
    if (pointsPaise > 0) {
      payments.add({'mode': 'loyalty', 'amount': fromPaise(pointsPaise)});
    }
    if (_split) {
      var any = false;
      for (final e in _splitAmounts.entries) {
        if ((num.tryParse(e.value.text) ?? 0) > 0) {
          payments.add({'mode': e.key, 'amount': e.value.text.trim()});
          any = true;
        }
      }
      if (!any && rest > 0) {
        showError(context, 'Enter the split amounts.');
        return;
      }
    } else if (rest > 0) {
      payments.add({
        'mode': _mode,
        if (pointsPaise > 0) 'amount': fromPaise(rest),
      });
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
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (inv.tokenNumber != null) ...[
                Text(
                  'Token ${inv.tokenNumber}',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text('${money(inv.grandTotal)} paid by ${inv.paidBy}'),
              if (inv.pointsBalance != null &&
                  (inv.pointsEarned > 0 || inv.pointsRedeemed > 0)) ...[
                const SizedBox(height: 8),
                Text(
                  [
                    if (inv.pointsRedeemed > 0)
                      'Used ${inv.pointsRedeemed} points',
                    if (inv.pointsEarned > 0)
                      'Earned ${inv.pointsEarned} points',
                    'Balance ${inv.pointsBalance}',
                  ].join(' · '),
                ),
              ],
            ],
          ),
          actions: [
            if (inv.feedbackUrl.isNotEmpty &&
                _mobile(inv.customerPhone) != null)
              TextButton(
                onPressed: () => launchUrl(
                  feedbackWhatsAppUri(
                    _mobile(inv.customerPhone)!,
                    AppScope.of(context).restaurant?.name ?? '',
                    inv.feedbackUrl,
                  ),
                  mode: LaunchMode.externalApplication,
                ),
                child: const Text('Feedback link on WhatsApp'),
              ),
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

  /// True when a money string from the server is above zero (no float maths).
  static bool _positive(Object? v) {
    final s = (v ?? '').toString();
    return s.isNotEmpty && !s.startsWith('-') && RegExp(r'[1-9]').hasMatch(s);
  }

  Widget _couponSection() {
    final applied = _coupon;
    final p = _preview;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text('Coupon', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        if (applied != null)
          InputChip(
            avatar: const Icon(Icons.local_offer, size: 18),
            label: Text(
              p != null && _positive(p['coupon_discount'])
                  ? '$applied · -${money(p['coupon_discount'] as String)}'
                  : applied,
            ),
            onDeleted: _busy ? null : _removeCoupon,
          )
        else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _couponCtl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    isDense: true,
                    border: const OutlineInputBorder(),
                    hintText: 'Coupon code',
                    errorText: _couponError,
                    errorMaxLines: 2,
                  ),
                  onSubmitted: _applyCoupon,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: _busy ? null : () => _applyCoupon(_couponCtl.text),
                child: const Text('Apply'),
              ),
            ],
          ),
          if (_coupons.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final c in _coupons)
                    ActionChip(
                      label: Text(c.code),
                      tooltip: c.summary,
                      onPressed: _busy ? null : () => _applyCoupon(c.code),
                    ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _customerCard(Customer c) => Card(
    margin: const EdgeInsets.only(top: 8),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${c.displayName} · ${c.points} points · ${c.visits} visits',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (c.canRedeem)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                'Pay with points (up to ${money(c.redeemableValue)})',
              ),
              value: _usePoints,
              onChanged: _preview == null ? null : _togglePoints,
            )
          else
            const Text('Not enough points to use yet.'),
          if (_usePoints)
            TextField(
              controller: _pointsAmount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Amount paid with points (₹)',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
        ],
      ),
    ),
  );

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
                        if (_positive(p['bill_discount']))
                          _row(
                            'Discount',
                            '-${money(p['bill_discount'] as String)}',
                          ),
                        if (_positive(p['coupon_discount']))
                          _row(
                            'Coupon ${p['coupon_code'] ?? ''}',
                            '-${money(p['coupon_discount'] as String)}',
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
          if (_has('coupons')) _couponSection(),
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
                  onChanged: _phoneChanged,
                ),
              ),
            ],
          ),
          if (_custNew)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('New customer. Points start with this bill.'),
            ),
          if (_cust != null) _customerCard(_cust!),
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
