import 'dart:async';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import '../core/api.dart';
import '../core/store.dart';
import 'ai_service.dart';
import 'auth_service.dart';
import 'library_service.dart';
import 'manga_service.dart';
import 'notification_service.dart';
import 'offline_service.dart';
import 'settings_service.dart';
import 'translation_service.dart';

/// Bộ dịch vụ dùng chung toàn ứng dụng.
late Services app;

class Services {
  Services(this.api, this.store, this.offline)
    : auth = AuthService(api, store) {
    library = LibraryService(api, auth, store);
    settings = SettingsService(api, auth, store);
    notices = NotificationService(api, auth, settings);
    i18n = TranslationService(settings);
    manga = MangaService(api, offline);
    ai = AiService(api);
  }

  static Future<Services> open() async {
    await Hive.initFlutter('raiku');
    final store = HiveStore(await Hive.openBox<String>('store'));
    final api = Api();
    return Services(
      api,
      store,
      OfflineService(
        api,
        await Hive.openBox<String>('downloads'),
        await Hive.openBox<String>('partials'),
        await Hive.openLazyBox<Uint8List>('blobs'),
      ),
    );
  }

  final Api api;
  final Store store;
  final OfflineService offline;
  final AuthService auth;
  late final LibraryService library;
  late final SettingsService settings;
  late final NotificationService notices;
  late final TranslationService i18n;
  late final MangaService manga;
  late final AiService ai;

  /// Việc chạy nền: kiểm tra phiên, đồng bộ khi có mạng lại, hỏi thông báo mỗi phút.
  void start() {
    unawaited(auth.restore());
    unawaited(notices.refresh());
    Connectivity().onConnectivityChanged.listen((r) {
      if (!r.contains(ConnectivityResult.none)) reconnect();
    });
    AppLifecycleListener(onResume: reconnect);
    Timer.periodic(const Duration(minutes: 1), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (state != null && state != AppLifecycleState.resumed) return;
      unawaited(notices.refresh());
      if (library.hasPending) unawaited(library.sync());
    });
  }

  void reconnect() {
    unawaited(library.sync());
    settings.retry();
  }
}
