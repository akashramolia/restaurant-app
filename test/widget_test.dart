import 'package:aristo_restaurant/core/api.dart';
import 'package:aristo_restaurant/core/format.dart';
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

  testWidgets('shows the sign-in screen when signed out', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final session = Session(
      Api(client: MockClient((_) async => http.Response('{}', 200))),
    );
    await tester.pumpWidget(RestaurantApp(session: session));
    expect(find.text('Aristo Restaurant'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });
}
