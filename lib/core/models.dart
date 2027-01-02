// Plain data classes for the API's JSON.

String _s(dynamic v) => v?.toString() ?? '';

class AppUser {
  AppUser(this.json);
  final Map<String, dynamic> json;
  int get id => json['id'] as int;
  String get name => _s(json['name']);
  String get email => _s(json['email']);
  String get role => _s(json['role']);

  bool get canManage => role == 'owner' || role == 'manager';
  bool get canBill => canManage || role == 'cashier';
  bool get canTakeOrders => canBill || role == 'waiter';
  bool get canUseKitchen => canManage || role == 'kitchen';
}

class Restaurant {
  Restaurant(this.json);
  final Map<String, dynamic> json;
  int get id => json['id'] as int;
  String get name => _s(json['name']);
  String get serviceChargePercent => _s(json['service_charge_percent']);
  bool get hasServiceCharge => (double.tryParse(serviceChargePercent) ?? 0) > 0;
  bool get tokenEnabled => json['token_enabled'] == true;

  /// Features the Aristo admin switched on for this restaurant. A feature
  /// the server does not list yet (older server) counts as on.
  bool has(String feature) {
    final f = json['features'];
    return f is! Map || f[feature] != false;
  }
}

class MenuItem {
  MenuItem(this.json);
  final Map<String, dynamic> json;
  int get id => json['id'] as int;
  int get categoryId => json['category_id'] as int;
  String get name => _s(json['name']);
  String get shortCode => _s(json['short_code']);
  String get foodType => _s(json['food_type']);
  String get price => _s(json['price']);
  bool get isAvailable => json['is_available'] == true;
}

class MenuCategory {
  MenuCategory(this.json)
    : items = ((json['items'] as List?) ?? [])
          .map((e) => MenuItem(e as Map<String, dynamic>))
          .toList();
  final Map<String, dynamic> json;
  final List<MenuItem> items;
  int get id => json['id'] as int;
  String get name => _s(json['name']);
}

class TableInfo {
  TableInfo(this.json);
  final Map<String, dynamic> json;
  int get id => json['id'] as int;
  String get name => _s(json['name']);
  String get area => _s(json['area']);
  int get seats => (json['seats'] as num?)?.toInt() ?? 0;
  bool get occupied => json['status'] == 'occupied';
  Map<String, dynamic>? get openOrder =>
      json['open_order'] as Map<String, dynamic>?;
  int? get openOrderId => openOrder?['id'] as int?;
  String get openAmount => _s(openOrder?['amount']);
}

class OrderLine {
  OrderLine(this.json);
  final Map<String, dynamic> json;
  int get id => json['id'] as int;
  String get name => _s(json['name']);
  String get foodType => _s(json['food_type']);
  String get quantity => _s(json['quantity']);
  String get price => _s(json['price']);
  String get amount => _s(json['amount']);
  String get notes => _s(json['notes']);
  String get status => _s(json['status']);
  bool get cancelled => status == 'cancelled';
  bool get sent => json['kot_id'] != null;
}

class Order {
  Order(this.json)
    : items = ((json['items'] as List?) ?? [])
          .map((e) => OrderLine(e as Map<String, dynamic>))
          .toList();
  final Map<String, dynamic> json;
  final List<OrderLine> items;
  int get id => json['id'] as int;
  int get number => (json['number'] as num).toInt();
  String get type => _s(json['type']);
  String get status => _s(json['status']);
  bool get isOpen => status == 'open';
  bool get isDineIn => type == 'dine_in';
  int? get mergedIntoOrderId => json['merged_into_order_id'] as int?;
  String? get tableName => (json['table'] as Map?)?['name']?.toString();
  String get itemTotal => _s(json['item_total']);
  int get itemCount => (json['item_count'] as num?)?.toInt() ?? 0;
  int get unsentCount => (json['unsent_count'] as num?)?.toInt() ?? 0;
  String get customerName => _s(json['customer_name']);
  int? get invoiceId => json['invoice_id'] as int?;
  int? get tokenNumber => (json['token_number'] as num?)?.toInt();
  String get tokenStatus => _s(json['token_status']);

  String get label {
    final where = type == 'dine_in' && tableName != null
        ? 'Table $tableName'
        : typeLabel(type);
    final token = tokenNumber != null ? ' · Token $tokenNumber' : '';
    return '#$number · $where$token';
  }
}

String typeLabel(String type) => switch (type) {
  'dine_in' => 'Dine-in',
  'takeaway' => 'Takeaway',
  'delivery' => 'Delivery',
  _ => type,
};

class Kot {
  Kot(this.json)
    : items = ((json['items'] as List?) ?? [])
          .map((e) => OrderLine(e as Map<String, dynamic>))
          .toList();
  final Map<String, dynamic> json;
  final List<OrderLine> items;
  int get id => json['id'] as int;
  int get number => (json['number'] as num).toInt();
  String get status => _s(json['status']);
  Map<String, dynamic> get order => json['order'] as Map<String, dynamic>;
  int? get tokenNumber => (order['token_number'] as num?)?.toInt();
  String get where {
    final t = order['table'];
    final place = t != null ? 'Table $t' : typeLabel(_s(order['type']));
    return tokenNumber != null ? '$place · Token $tokenNumber' : place;
  }

  DateTime? get createdAt => DateTime.tryParse(_s(json['created_at']));
}

class Invoice {
  Invoice(this.json);
  final Map<String, dynamic> json;
  int get id => json['id'] as int;
  String get number => _s(json['number']);
  String get grandTotal => _s(json['grand_total']);
  String get status => _s(json['status']);
  String get printUrl => _s(json['print_url']);
  DateTime? get date => DateTime.tryParse(_s(json['date']));
  List<Map<String, dynamic>> get payments =>
      ((json['payments'] as List?) ?? []).cast<Map<String, dynamic>>();
  String get paidBy =>
      payments.map((p) => _s(p['mode']).toUpperCase()).toSet().join(' + ');
  Map<String, dynamic> get order => json['order'] as Map<String, dynamic>;
  int? get tokenNumber => (order['token_number'] as num?)?.toInt();
  String get couponCode => _s(json['coupon_code']);
  String get customerPhone => _s(json['customer_phone']);
  String get feedbackUrl => _s(json['feedback_url']);
  Map<String, dynamic>? get loyalty => json['loyalty'] as Map<String, dynamic>?;
  int get pointsEarned => (loyalty?['earned'] as num?)?.toInt() ?? 0;
  int get pointsRedeemed => (loyalty?['redeemed'] as num?)?.toInt() ?? 0;
  int? get pointsBalance => (loyalty?['balance'] as num?)?.toInt();
}

class Customer {
  Customer(this.json);
  final Map<String, dynamic> json;
  int get id => json['id'] as int;
  String get phone => _s(json['phone']);
  String get name => _s(json['name']);
  String get displayName => name.isEmpty ? 'Guest' : name;
  int get visits => (json['visits'] as num?)?.toInt() ?? 0;
  String get totalSpent => _s(json['total_spent']);
  int get points => (json['points_balance'] as num?)?.toInt() ?? 0;

  /// Rupees the customer can pay with points now ("0.00" when loyalty is off or below the minimum).
  String get redeemableValue => _s(json['redeemable_value']);
  bool get canRedeem => (num.tryParse(redeemableValue) ?? 0) > 0;
  bool get smsOptIn => json['sms_opt_in'] == true;
  String get notes => _s(json['notes']);
  DateTime? get lastVisit => DateTime.tryParse(_s(json['last_visit_at']));
  List<Map<String, dynamic>> get history =>
      ((json['history'] as List?) ?? []).cast<Map<String, dynamic>>();
}

/// A coupon code the cashier can apply on a bill (GET /coupons).
class Coupon {
  Coupon(this.json);
  final Map<String, dynamic> json;
  int get id => json['id'] as int;
  String get code => _s(json['code']);
  String get summary => _s(json['summary']);
  String get description => _s(json['description']);
}

/// An order a customer placed from a table QR code or the kiosk, waiting for staff.
class SelfOrder {
  SelfOrder(this.json)
    : items = ((json['items'] as List?) ?? [])
          .map((e) => e as Map<String, dynamic>)
          .toList();
  final Map<String, dynamic> json;
  final List<Map<String, dynamic>> items;
  int get id => json['id'] as int;
  String get code => _s(json['code']);
  String get source => _s(json['source']);
  String get status => _s(json['status']);
  String? get tableName => (json['table'] as Map?)?['name']?.toString();
  String get customerName => _s(json['customer_name']);
  String get customerPhone => _s(json['customer_phone']);
  String get notes => _s(json['notes']);
  String get total => _s(json['total']);
  DateTime? get createdAt => DateTime.tryParse(_s(json['created_at']));

  String get label {
    if (source == 'table') return '$code · Table ${tableName ?? '?'}';
    final who = customerName.isEmpty ? '' : ' · $customerName';
    return '$code · Kiosk$who';
  }
}

/// An outlet of a chain the login can work in.
class Outlet {
  Outlet(this.json);
  final Map<String, dynamic> json;
  int get id => json['id'] as int;
  String get name => _s(json['name']);
  String get city => _s(json['city']);
  bool get isHome => json['is_home'] == true;
  bool get isCurrent => json['is_current'] == true;
}

/// A token on the counter queue (GET /tokens): preparing, ready or collected.
class TokenEntry {
  TokenEntry(this.json);
  final Map<String, dynamic> json;
  int get orderId => json['order_id'] as int;
  int get orderNumber => (json['order_number'] as num).toInt();
  int get tokenNumber => (json['token_number'] as num).toInt();
  String get status => _s(json['status']);
  String get customerName => _s(json['customer_name']);
  DateTime? get createdAt => DateTime.tryParse(_s(json['created_at']));
  DateTime? get readyAt => DateTime.tryParse(_s(json['ready_at']));
}
