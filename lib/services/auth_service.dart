import 'package:flutter/foundation.dart';

import '../core/api.dart';
import '../core/store.dart';
import '../models.dart';

class AuthService extends ChangeNotifier {
  AuthService(this.api, this.store) {
    api.token = () => token;
    final cached = store.readJson<Json?>('raiku_user', null);
    if (cached != null) user = User.fromJson(cached);
  }
  final Api api;
  final Store store;
  User? user;

  String? get token => store.get('raiku_token');
  bool get isLoggedIn => token != null && user != null;

  /// Kiểm tra lại phiên đã lưu khi mở ứng dụng.
  Future<void> restore() async {
    final checked = token;
    if (checked == null) return;
    try {
      final fresh = User.fromJson(await api.get('/auth/me', auth: true));
      if (token == checked) _storeUser(fresh);
    } on ApiException catch (e) {
      if (token == checked && (e.status == 401 || e.status == 422)) clear();
    }
  }

  Future<User> refreshUser() async {
    final fresh = User.fromJson(await api.get('/auth/me', auth: true));
    _storeUser(fresh);
    return fresh;
  }

  void _storeUser(User value) {
    store.writeJson('raiku_user', value.toJson());
    user = value;
    notifyListeners();
  }

  void _signIn(dynamic response) {
    store.set('raiku_token', response['access_token']);
    _storeUser(User.fromJson((response['user'] as Map).cast()));
  }

  Future<void> login(String email, String password) async => _signIn(
    await api.post('/auth/login', {'email': email, 'password': password}),
  );

  Future<({List<String> providers, bool passwordReset})>
  oauthProviders() async {
    final r = await api.get('/auth/oauth/providers');
    return (
      providers: [
        for (final p in jsonList(r['data']))
          if (p['enabled'] == true) p['id'] as String,
      ],
      passwordReset: r['password_reset'] == true,
    );
  }

  Future<void> exchangeOAuth(String ticket) async =>
      _signIn(await api.post('/auth/oauth/exchange', {'ticket': ticket}));

  Future<String?> register(String email, String password, String name) async =>
      (await api.post('/auth/register', {
            'email': email,
            'password': password,
            'full_name': name,
          }))['message']
          as String?;

  Future<void> updateProfile(Json value) async =>
      _storeUser(User.fromJson(await api.put('/auth/profile', value)));

  Future<void> changePassword(String current, String next) => api.put(
    '/auth/password',
    {'current_password': current, 'password': next},
  );

  Future<String?> forgotPassword(String email) async =>
      (await api.post('/auth/forgot-password', {'email': email}))['message']
          as String?;

  Future<String?> resetPassword(String token, String password) async =>
      (await api.post('/auth/reset-password', {
            'token': token,
            'password': password,
          }))['message']
          as String?;

  void clear() {
    store.remove('raiku_token');
    store.remove('raiku_user');
    user = null;
    notifyListeners();
  }

  Future<void> logout() async {
    final old = token;
    clear();
    try {
      await api.send('POST', '/auth/logout', body: {}, bearer: old);
    } on ApiException {
      // Đăng xuất trên thiết bị vẫn có hiệu lực khi mất mạng.
    }
  }
}
