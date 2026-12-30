import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api.dart';
import '../core/store.dart';
import '../models.dart';
import 'auth_service.dart';

/// Theo dõi, lịch sử và hàng đợi đồng bộ với server.
class LibraryService extends ChangeNotifier {
  LibraryService(this.api, this.auth, this.store) {
    auth.addListener(_userChanged);
    _userChanged();
  }
  final Api api;
  final AuthService auth;
  final Store store;

  List<String> follows = [];
  List<HistoryItem> history = [];
  String syncMessage = '';
  String _owner = 'guest';
  bool _syncing = false;

  void _userChanged() {
    _owner = auth.user?.id ?? 'guest';
    follows = store.readJson<List>(_key('follows'), []).cast<String>().toList();
    history = _readHistory(_key('history'));
    notifyListeners();
    unawaited(sync());
  }

  String _key(String name) =>
      _owner == 'guest' ? 'raiku_$name' : 'raiku_${_owner}_$name';
  List<HistoryItem> _readHistory(String key) =>
      jsonList(store.readJson<List>(key, []))
          .map(HistoryItem.fromJson)
          .toList();
  List<Json> _pending() => jsonList(store.readJson<List>(_key('pending'), []));

  void _saveFollows() => store.writeJson(_key('follows'), follows);
  void _saveHistoryList() =>
      store.writeJson(_key('history'), [for (final h in history) h.toJson()]);

  void _queue(String type, String mangaId, Json value) {
    if (_owner == 'guest') return;
    store.writeJson(_key('pending'), [
      ..._pending().where(
        (op) => op['mangaId'] != mangaId || op['type'] != type,
      ),
      {'id': uuid(), 'type': type, 'mangaId': mangaId, 'value': value},
    ]);
    unawaited(sync());
  }

  bool get hasPending => _owner != 'guest' && _pending().isNotEmpty;

  Future<void> sync() async {
    if (_owner == 'guest' || _syncing) return;
    final owner = _owner, bearer = auth.token;
    _syncing = true;
    var succeeded = false;
    _message('Đang đồng bộ…');
    try {
      var operations = _pending();
      while (operations.isNotEmpty && _owner == owner) {
        final op = operations.first;
        final kind = op['type'] == 'follow' ? 'follow' : 'history';
        final path = '/library/$kind/${op['mangaId']}';
        try {
          await (op['type'] == 'remove'
              ? api.send('DELETE', path, bearer: bearer)
              : api.send('PUT', path, body: op['value'], bearer: bearer));
        } on ApiException catch (e) {
          // Truyện đã bị gỡ hoặc dữ liệu hỏng: bỏ riêng thao tác này để
          // các thao tác phía sau không bị kẹt.
          if (e.status != 400 && e.status != 404) rethrow;
        }
        if (_owner != owner) break;
        store.writeJson(
          _key('pending'),
          _pending().where((x) => x['id'] != op['id']).toList(),
        );
        operations = _pending();
      }
      if (_owner == owner) {
        final r = await api.send('GET', '/library', bearer: bearer);
        if (_owner == owner && _pending().isEmpty) {
          follows = (r['follows'] as List).cast<String>().toList();
          history = jsonList(r['history']).map(HistoryItem.fromJson).toList();
          _saveFollows();
          _saveHistoryList();
          _message('Đã đồng bộ');
        }
      }
      succeeded = true;
    } on ApiException {
      if (_owner == owner) {
        _message(
          'Chưa đồng bộ được. Dữ liệu đã giữ trên thiết bị; thử lại khi có mạng hoặc đăng nhập lại.',
        );
      }
    } finally {
      _syncing = false;
      if (_owner != owner || (succeeded && _pending().isNotEmpty)) {
        unawaited(sync());
      }
    }
  }

  void _message(String value) {
    syncMessage = value;
    notifyListeners();
  }

  /// Chuyển yêu thích và lịch sử của khách sang tài khoản đang đăng nhập.
  void importGuest() {
    if (_owner == 'guest') return;
    for (final id
        in store.readJson<List>('raiku_follows', []).whereType<String>()) {
      if (!isFollowed(id)) toggleFollow(id);
    }
    for (final item in _readHistory('raiku_history')) {
      if (lastRead(item.mangaId) == null) saveHistory(item);
    }
  }

  bool isFollowed(String id) => follows.contains(id);

  void toggleFollow(String id) {
    final followed = !isFollowed(id);
    follows = followed
        ? [...follows, id]
        : follows.where((x) => x != id).toList();
    _saveFollows();
    notifyListeners();
    _queue('follow', id, {'followed': followed});
  }

  HistoryItem? lastRead(String id) =>
      history.where((h) => h.mangaId == id).firstOrNull;

  void saveHistory(HistoryItem item) {
    history = [
      item,
      ...history.where((h) => h.mangaId != item.mangaId),
    ].take(200).toList();
    _saveHistoryList();
    notifyListeners();
    _queue('history', item.mangaId, {
      'chapterId': item.chapterId,
      'page': item.page,
    });
  }

  void removeHistory(String id) {
    history = history.where((h) => h.mangaId != id).toList();
    _saveHistoryList();
    notifyListeners();
    _queue('remove', id, {});
  }

  Future<void> recordRead(String mangaId, String chapterId) async {
    var visitor = store.get('raiku_reader_id');
    if (visitor == null) {
      visitor = uuid();
      store.set('raiku_reader_id', visitor);
    }
    try {
      await api.send(
        'POST',
        '/reads/$mangaId/$chapterId',
        body: {},
        auth: true,
        headers: {'X-Reader-Id': visitor},
      );
    } on ApiException {
      // Đếm lượt đọc không được làm gián đoạn việc đọc.
    }
  }
}
