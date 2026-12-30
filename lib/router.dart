import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/api.dart';
import 'pages/admin_page.dart';
import 'pages/auth_page.dart';
import 'pages/browse_pages.dart';
import 'pages/detail_page.dart';
import 'pages/home_page.dart';
import 'pages/library_pages.dart';
import 'pages/reader_page.dart';
import 'pages/settings_pages.dart';
import 'services/services.dart';

const _tabs = {'/', '/genre', '/follow', '/account'};

Page<void> _page(GoRouterState state, Widget child) {
  // Web và các tab chính đổi trang tức thì; trang con trên điện thoại có hiệu ứng.
  final instant = kIsWeb || _tabs.contains(state.uri.path);
  return instant
      ? NoTransitionPage(key: state.pageKey, child: child)
      : MaterialPage(key: state.pageKey, child: child);
}

GoRoute _route(
  String path,
  Widget Function(GoRouterState) build, {
  GoRouterRedirect? redirect,
  ExitCallback? onExit,
  List<RouteBase> routes = const [],
}) => GoRoute(
  path: path,
  redirect: redirect,
  onExit: onExit,
  pageBuilder: (context, state) => _page(state, build(state)),
  routes: routes,
);

/// Đường dẫn cũ của bản web, giữ để liên kết đã chia sẻ vẫn mở được.
const _aliases = {
  'app/oauth2': '/oauth',
  'library': '/follow',
  'library/follow': '/follow',
  'library/history': '/history',
  'library/offline': '/offline',
  'app': '/account',
  'app/myaccount': '/account',
  'app/about': '/about',
  'app/settings': '/settings',
  'app/settings/language': '/settings',
  'app/settings/notification': '/settings',
  'app/settings/check-network': '/settings',
};

Future<String?> _staffOnly(BuildContext context, GoRouterState state) async {
  if (app.auth.token == null) return '/account';
  try {
    return (await app.auth.refreshUser()).isStaff ? null : '/account';
  } on ApiException {
    return '/account';
  }
}

GoRouter buildRouter({String? initialLocation}) => GoRouter(
  initialLocation: initialLocation,
  errorPageBuilder: (context, state) => _page(state, const NotFoundPage()),
  routes: [
    _route(
      '/',
      (_) => const HomePage(),
      routes: [
        _route('genre', (s) => GenrePage(s.uri)),
        _route('search', (s) => SearchPage(s.uri)),
        _route('trending', (_) => const TrendingPage()),
        _route('follow', (_) => const FollowPage()),
        _route('history', (_) => const HistoryPage()),
        _route('offline', (_) => const OfflinePage()),
        _route('settings', (_) => const SettingsPage()),
        _route('about', (_) => const AboutPage()),
        _route(
          'admin',
          (_) => const AdminPage(),
          redirect: _staffOnly,
          onExit: (_, _) => AdminPage.canLeave(),
        ),
        _route(
          'comic/:id',
          (s) => DetailPage(
            s.pathParameters['id']!,
            key: ValueKey(s.pathParameters['id']),
          ),
          routes: [
            _route(':chapId', (s) {
              final chapter = s.pathParameters['chapId']!.replaceFirst(
                'chap-',
                '',
              );
              return ReaderPage(
                key: ValueKey(chapter),
                mangaId: s.pathParameters['id']!,
                chapterId: chapter,
                offline: s.uri.queryParameters['offline'] == '1',
              );
            }),
          ],
        ),
        for (final path in const [
          'account',
          'login',
          'oauth',
          'forgot-password',
          'reset-password',
          'app/sign-in',
          'app/sign-up',
          'app/forgot-password',
        ])
          _route(path, (s) => AuthPage(s.uri)),
        for (final e in _aliases.entries)
          GoRoute(
            path: e.key,
            redirect: (_, s) =>
                s.uri.query.isEmpty ? e.value : '${e.value}?${s.uri.query}',
          ),
      ],
    ),
  ],
);
