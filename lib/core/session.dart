import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'models.dart';

/// Signed-in user, restaurant and the API client. Token is kept on the device.
class Session {
  Session(this.api);

  final Api api;
  AppUser? user;
  Restaurant? restaurant;

  /// Outlets of the chain (null until loaded; one item = no chain).
  List<Outlet>? outlets;

  bool get canSwitchOutlet => (outlets?.length ?? 0) > 1;

  bool get signedIn => api.token != null && user != null;

  static const _key = 'session_v1';
  static const _outletKey = 'outlet_v1';

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      api.token = m['token'] as String?;
      user = AppUser(m['user'] as Map<String, dynamic>);
      restaurant = Restaurant(m['restaurant'] as Map<String, dynamic>);
      final outlet = prefs.getInt(_outletKey);
      if (outlet != null) {
        api.outletId = outlet;
        final saved = prefs.getString('$_outletKey.restaurant');
        if (saved != null) {
          restaurant = Restaurant(jsonDecode(saved) as Map<String, dynamic>);
        }
      }
    } catch (_) {
      await prefs.remove(_key);
      await prefs.remove(_outletKey);
    }
  }

  /// Outlets this login can work in. Cached; pass refresh to reload.
  Future<List<Outlet>> loadOutlets({bool refresh = false}) async {
    final cached = outlets;
    if (cached != null && !refresh) return cached;
    final res = await api.get('/outlets') as Map<String, dynamic>;
    final list = (res['data'] as List)
        .map((e) => Outlet(e as Map<String, dynamic>))
        .toList();
    outlets = list;
    return list;
  }

  /// Back to the login's own outlet (used when the server refuses the pick).
  Future<void> resetOutlet() async {
    api.outletId = null;
    outlets = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_outletKey);
    await prefs.remove('$_outletKey.restaurant');
    final raw = prefs.getString(_key);
    if (raw != null) {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      restaurant = Restaurant(m['restaurant'] as Map<String, dynamic>);
    }
  }

  /// Work in another outlet of the chain. The server checks the outlet.
  Future<void> switchOutlet(Outlet outlet) async {
    final before = api.outletId;
    api.outletId = outlet.isHome ? null : outlet.id;
    try {
      final res = await api.get('/auth/me') as Map<String, dynamic>;
      restaurant = Restaurant(res['restaurant'] as Map<String, dynamic>);
    } catch (_) {
      api.outletId = before;
      rethrow;
    }
    outlets = null;
    final prefs = await SharedPreferences.getInstance();
    final id = api.outletId;
    if (id == null) {
      await prefs.remove(_outletKey);
      await prefs.remove('$_outletKey.restaurant');
    } else {
      await prefs.setInt(_outletKey, id);
      await prefs.setString(
        '$_outletKey.restaurant',
        jsonEncode(restaurant!.json),
      );
    }
  }

  /// Reloads the restaurant (name, settings and the admin's feature
  /// switches) so a feature switched off on the web hides here too.
  Future<void> refreshRestaurant() async {
    if (!signedIn) return;
    final res = await api.get('/auth/me') as Map<String, dynamic>;
    final fresh = Restaurant(res['restaurant'] as Map<String, dynamic>);
    restaurant = fresh;
    final prefs = await SharedPreferences.getInstance();
    if (api.outletId != null) {
      await prefs.setString('$_outletKey.restaurant', jsonEncode(fresh.json));
      return;
    }
    final raw = prefs.getString(_key);
    if (raw == null) return;
    final m = jsonDecode(raw) as Map<String, dynamic>;
    m['restaurant'] = fresh.json;
    await prefs.setString(_key, jsonEncode(m));
  }

  Future<void> login(String email, String password) async {
    final res = await api.post('/auth/login', {
      'email': email.trim(),
      'password': password,
      'device_name': 'restaurant-app',
    }) as Map<String, dynamic>;
    api.token = res['token'] as String;
    api.outletId = null;
    outlets = null;
    user = AppUser(res['user'] as Map<String, dynamic>);
    restaurant = Restaurant(res['restaurant'] as Map<String, dynamic>);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(res));
    await prefs.remove(_outletKey);
    await prefs.remove('$_outletKey.restaurant');
  }

  Future<void> logout({bool callServer = true}) async {
    if (callServer && api.token != null) {
      try {
        await api.post('/auth/logout');
      } catch (_) {}
    }
    api.token = null;
    api.outletId = null;
    user = null;
    restaurant = null;
    outlets = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    await prefs.remove(_outletKey);
    await prefs.remove('$_outletKey.restaurant');
  }
}
