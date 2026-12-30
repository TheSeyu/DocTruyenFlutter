import 'package:flutter/foundation.dart';

import '../core/api.dart';
import '../models.dart';
import 'auth_service.dart';
import 'settings_service.dart';

class NotificationService extends ChangeNotifier {
  NotificationService(this.api, this.auth, this.settings) {
    auth.addListener(() {
      items = [];
      refresh();
    });
  }
  final Api api;
  final AuthService auth;
  final SettingsService settings;
  List<Notice> items = [];
  String error = '';

  int get unread => items.where((n) => !n.read).length;

  Future<void> refresh() async {
    if (!auth.isLoggedIn || !settings.value.notifications) {
      items = [];
      notifyListeners();
      return;
    }
    final uid = auth.user?.id;
    try {
      final r = await api.get('/notifications', auth: true);
      if (uid != auth.user?.id) return;
      items = jsonList(r['data']).map(Notice.fromJson).toList();
      error = '';
    } on ApiException {
      error = 'Không tải được thông báo';
    }
    notifyListeners();
  }

  Future<void> markRead(List<String> ids) async {
    if (ids.isEmpty || !auth.isLoggedIn) return;
    final uid = auth.user?.id;
    try {
      await api.put('/notifications/read', {'ids': ids});
      if (uid != auth.user?.id) return;
      items = [for (final n in items) ids.contains(n.id) ? n.asRead() : n];
    } on ApiException {
      error = 'Chưa lưu được trạng thái đã đọc';
    }
    notifyListeners();
  }
}
