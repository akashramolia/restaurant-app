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

  test('token numbers on orders, KOTs, bills and the queue', () {
    final o = Order({
      'id': 3,
      'number': 9,
      'type': 'takeaway',
      'status': 'open',
      'token_number': 4,
      'token_status': 'preparing',
      'items': [],
    });
    expect(o.label, '#9 · Takeaway · Token 4');
    expect(o.tokenStatus, 'preparing');
    final k = Kot({
      'id': 1,
      'number': 2,
      'status': 'pending',
      'order': {'id': 3, 'number': 9, 'type': 'takeaway', 'token_number': 4},
      'items': [],
    });
    expect(k.where, 'Takeaway · Token 4');
    expect(
      Invoice({
        'id': 1,
        'order': {'id': 3, 'token_number': 4},
      }).tokenNumber,
      4,
    );
    final t = TokenEntry({
      'order_id': 3,
      'order_number': 9,
      'token_number': 4,
      'status': 'ready',
      'customer_name': 'Ravi',
    });
    expect(t.tokenNumber, 4);
    expect(t.status, 'ready');
    expect(Restaurant({'id': 1, 'token_enabled': true}).tokenEnabled, isTrue);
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

  test('paise helpers add money exactly', () {
    expect(toPaise('210.50'), 21050);
    expect(toPaise('210.5'), 21050);
    expect(toPaise('210'), 21000);
    expect(toPaise('abc'), isNull);
    expect(fromPaise(21050 - 10000), '110.50');
    expect(fromPaise(5), '0.05');
    expect(fromPaise(-150), '-1.50');
  });

  test('customer and invoice loyalty fields', () {
    final c = Customer({
      'id': 3,
      'phone': '9876543210',
      'name': '',
      'points_balance': 120,
      'redeemable_value': '120.00',
      'visits': 4,
      'sms_opt_in': true,
    });
    expect(c.displayName, 'Guest');
    expect(c.canRedeem, isTrue);
    expect(Customer({'id': 1, 'redeemable_value': '0.00'}).canRedeem, isFalse);

    final inv = Invoice({
      'id': 1,
      'customer_phone': '9876543210',
      'feedback_url': 'https://example.test/feedback/abc',
      'loyalty': {'earned': 5, 'redeemed': 100, 'balance': 25},
    });
    expect(inv.pointsEarned, 5);
    expect(inv.pointsRedeemed, 100);
    expect(inv.pointsBalance, 25);
    expect(Invoice({'id': 2}).pointsBalance, isNull);
  });

  test('feedback link opens a WhatsApp chat with the text typed in', () {
    final uri = feedbackWhatsAppUri(
      '9876543210',
      'Ganesh Dosa',
      'https://example.test/feedback/abc',
    );
    expect(uri.host, 'wa.me');
    expect(uri.path, '/919876543210');
    expect(uri.queryParameters['text'], contains('Ganesh Dosa'));
    expect(
      uri.queryParameters['text'],
      endsWith('https://example.test/feedback/abc'),
    );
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

  test('chain owner switches outlet with the X-Outlet-Id header', () async {
    SharedPreferences.setMockInitialValues({});
    final seen = <String?>[];
    final api = Api(
      client: MockClient((req) async {
        seen.add(req.headers['X-Outlet-Id']);
        if (req.url.path.endsWith('/outlets')) {
          return http.Response(
            '{"data":[{"id":1,"name":"Rajkot","is_home":true},'
            '{"id":2,"name":"Surat","city":"Surat"}]}',
            200,
          );
        }
        return http.Response('{"restaurant":{"id":2,"name":"Surat"}}', 200);
      }),
      base: 'https://example.test/api/v1',
    );
    final session = Session(api);
    final outlets = await session.loadOutlets();
    expect(session.canSwitchOutlet, isTrue);
    expect(outlets.first.isHome, isTrue);
    expect(outlets.last.city, 'Surat');

    await session.switchOutlet(outlets.last);
    expect(api.outletId, 2);
    expect(session.restaurant?.name, 'Surat');
    expect(seen.last, '2');

    await session.switchOutlet(outlets.first);
    expect(api.outletId, isNull);
  });

  test('feature switches from the admin hide menus', () {
    final old = Restaurant({'id': 1, 'name': 'Ganesh dosa'});
    expect(old.has('inventory'), isTrue);

    final r = Restaurant({
      'id': 1,
      'name': 'Ganesh dosa',
      'features': {'inventory': false, 'kitchen': true},
    });
    expect(r.has('inventory'), isFalse);
    expect(r.has('kitchen'), isTrue);
    expect(r.has('chain'), isTrue);
  });

  test('a switched-off feature refreshes the restaurant', () async {
    SharedPreferences.setMockInitialValues({});
    var featureOff = 0;
    final api = Api(
      client: MockClient((req) async {
        if (req.url.path.endsWith('/auth/me')) {
          return http.Response(
            '{"restaurant":{"id":1,"name":"Ganesh dosa",'
            '"features":{"inventory":false}}}',
            200,
          );
        }
        return http.Response(
          '{"message":"This feature is switched off for your restaurant.",'
          '"code":"FEATURE_OFF","feature":"inventory"}',
          403,
        );
      }),
      base: 'https://example.test/api/v1',
    )..onFeatureOff = () => featureOff++;
    await expectLater(
      api.get('/inventory/items'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'FEATURE_OFF')),
    );
    expect(featureOff, 1);

    final session = Session(api)
      ..user = AppUser({'id': 1, 'name': 'Mansi', 'role': 'owner'})
      ..restaurant = Restaurant({'id': 1, 'name': 'Ganesh dosa'});
    api.token = 't';
    expect(session.restaurant!.has('inventory'), isTrue);
    await session.refreshRestaurant();
    expect(session.restaurant!.has('inventory'), isFalse);
  });
}
