// Inventory data from /inventory. Quantities and money arrive as strings.

String _s(dynamic v) => v?.toString() ?? '';

/// A raw material with its live stock.
class StockItem {
  StockItem(this.json);
  final Map<String, dynamic> json;
  int get id => json['id'] as int;
  String get name => _s(json['name']);
  String get unit => _s(json['unit']);
  String get currentStock => _s(json['current_stock']);
  String get lowStockLevel => _s(json['low_stock_level']);
  String get costPrice => _s(json['cost_price']);
  String get stockValue => _s(json['stock_value']);
  bool get isLow => json['is_low'] == true;
  bool get isNegative => currentStock.startsWith('-');
  bool get hasAlert => lowStockLevel != '0' && lowStockLevel.isNotEmpty;

  /// "12.5 kg"
  String get stockLabel => '$currentStock $unit';
}

class Purchase {
  Purchase(this.json);
  final Map<String, dynamic> json;
  int get id => json['id'] as int;
  String get date => _s(json['date']);
  String get supplier => _s(json['supplier']);
  String get billNumber => _s(json['bill_number']);
  String get total => _s(json['total']);
  String get status => _s(json['status']);
  bool get cancelled => status == 'cancelled';
  List<Map<String, dynamic>> get items =>
      ((json['items'] as List?) ?? []).cast<Map<String, dynamic>>();

  /// "Paneer 2 kg, Oil 5 l"
  String get itemsLabel => items
      .map((i) => '${_s(i['name'])} ${_s(i['quantity'])} ${_s(i['unit'])}')
      .join(', ');
}

class StockMove {
  StockMove(this.json);
  final Map<String, dynamic> json;
  String get typeLabel => _s(json['type_label']);
  String get quantity => _s(json['quantity']);
  String get balanceAfter => _s(json['balance_after']);
  String get reference => _s(json['reference']);
  String get note => _s(json['note']);
  DateTime? get at => DateTime.tryParse(_s(json['at']));
  bool get isOut => quantity.startsWith('-');

  /// "+2" or "-0.45"
  String get signedQuantity => isOut ? quantity : '+$quantity';
}

/// True when [v] is a number above zero ("0.5" yes, "0" or "abc" no).
bool isPositiveNumber(String v) {
  final n = num.tryParse(v.trim());
  return n != null && n > 0;
}

/// True when [v] is a number of zero or more.
bool isNonNegativeNumber(String v) {
  final n = num.tryParse(v.trim());
  return n != null && n >= 0;
}
