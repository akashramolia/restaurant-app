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

  bool get signedIn => api.token != null && user != null;

  static const _key = 'session_v1';

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      api.token = m['token'] as String?;
      user = AppUser(m['user'] as Map<String, dynamic>);
      restaurant = Restaurant(m['restaurant'] as Map<String, dynamic>);
    } catch (_) {
      await prefs.remove(_key);
    }
  }

  Future<void> login(String email, String password) async {
    final res = await api.post('/auth/login', {
      'email': email.trim(),
      'password': password,
      'device_name': 'restaurant-app',
    }) as Map<String, dynamic>;
    api.token = res['token'] as String;
    user = AppUser(res['user'] as Map<String, dynamic>);
    restaurant = Restaurant(res['restaurant'] as Map<String, dynamic>);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(res));
  }

  Future<void> logout({bool callServer = true}) async {
    if (callServer && api.token != null) {
      try {
        await api.post('/auth/logout');
      } catch (_) {}
    }
    api.token = null;
    user = null;
    restaurant = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
