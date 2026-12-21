import 'package:aristo_restaurant/core/api.dart';
import 'package:aristo_restaurant/core/format.dart';
import 'package:aristo_restaurant/core/inventory_models.dart';
import 'package:aristo_restaurant/core/models.dart';
import 'package:aristo_restaurant/core/session.dart';
import 'package:aristo_restaurant/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('money formats API strings in rupees', () {
    expect(money('1234.50'), '₹1,234.50');
    expect(money('123456.00'), '₹1,23,456.00');
  });

  test('order label and roles', () {
    final o = Order({
      'id': 1,
      'number': 7,
      'type': 'dine_in',
      'table': {'id': 2, 'name': 'T2'},
      'status': 'open',
      'items': [],
    });
    expect(o.label, '#7 · Table T2');
    expect(AppUser({'id': 1, 'role': 'waiter'}).canBill, isFalse);
    expect(AppUser({'id': 1, 'role': 'cashier'}).canBill, isTrue);
    expect(AppUser({'id': 1, 'role': 'kitchen'}).canTakeOrders, isFalse);
  });

  test('QR and kiosk order labels', () {
    final t = SelfOrder({
      'id': 1,
      'code': 'Q3',
      'source': 'table',
      'table': {'id': 2, 'name': 'T2'},
      'items': [
        {'name': 'Masala Dosa', 'quantity': '2'},
      ],
    });
    expect(t.label, 'Q3 · Table T2');
    expect(t.items, hasLength(1));
    final k = SelfOrder({
      'id': 2,
      'code': 'Q4',
      'source': 'kiosk',
      'customer_name': 'Meena',
      'items': [],
    });
    expect(k.label, 'Q4 · Kiosk · Meena');
  });

  test('api shows the server message on errors', () async {
    final api = Api(
      client: MockClient(
        (_) async => http.Response(
          '{"message":"Table T1 already has an open order.","code":"TABLE_BUSY"}',
          422,
        ),
      ),
      base: 'https://example.test/api/v1',
    );
    await expectLater(
      api.post('/orders', {}),
      throwsA(
        isA<ApiException>()
            .having((e) => e.message, 'message', contains('open order'))
            .having((e) => e.code, 'code', 'TABLE_BUSY'),
      ),
    );
  });

  test('inventory models read stock, purchases and history', () {
    final low = StockItem({
      'id': 3,
      'name': 'Paneer',
      'unit': 'kg',
      'current_stock': '0.8',
      'low_stock_level': '1',
      'cost_price': '390.00',
      'is_low': true,
    });
    expect(low.stockLabel, '0.8 kg');
    expect(low.isLow, isTrue);
    expect(low.hasAlert, isTrue);
    expect(StockItem({'id': 1, 'current_stock': '-1.5'}).isNegative, isTrue);
    expect(StockItem({'id': 1, 'low_stock_level': '0'}).hasAlert, isFalse);

    final p = Purchase({
      'id': 9,
      'status': 'cancelled',
      'items': [
        {'name': 'Paneer', 'quantity': '2', 'unit': 'kg'},
        {'name': 'Oil', 'quantity': '5', 'unit': 'l'},
      ],
    });
    expect(p.itemsLabel, 'Paneer 2 kg, Oil 5 l');
    expect(p.cancelled, isTrue);

    expect(StockMove({'quantity': '-0.45'}).signedQuantity, '-0.45');
    expect(StockMove({'quantity': '2'}).signedQuantity, '+2');
    expect(isPositiveNumber('0.5'), isTrue);
    expect(isPositiveNumber('0'), isFalse);
    expect(isNonNegativeNumber('0'), isTrue);
    expect(isNonNegativeNumber('abc'), isFalse);
  });

  testWidgets('shows the sign-in screen when signed out', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final session = Session(
      Api(client: MockClient((_) async => http.Response('{}', 200))),
    );
    await tester.pumpWidget(RestaurantApp(session: session));
    expect(find.text('Aristo Restaurant'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  test('coupon, merged order and invoice coupon fields', () {
    final c = Coupon({
      'id': 3,
      'code': 'DOSA10',
      'summary': '10% off',
      'description': null,
    });
    expect(c.code, 'DOSA10');
    expect(c.summary, '10% off');
    expect(c.description, '');

    final merged = Order({
      'id': 2,
      'number': 8,
      'type': 'dine_in',
      'status': 'merged',
      'merged_into_order_id': 1,
      'items': [],
    });
    expect(merged.isOpen, isFalse);
    expect(merged.isDineIn, isTrue);
    expect(merged.mergedIntoOrderId, 1);

    final inv = Invoice({'id': 1, 'coupon_code': 'DOSA10', 'payments': []});
    expect(inv.couponCode, 'DOSA10');
  });
}
