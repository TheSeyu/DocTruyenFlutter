import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';

import 'core/theme.dart';
import 'router.dart';
import 'services/services.dart';
import 'services/translation_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: C.page,
    ),
  );
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Roboto',
    ], await rootBundle.loadString('assets/fonts/roboto_license.txt'));
  });
  app = await Services.open();
  app.start();
  runApp(RaikuApp(router: buildRouter()));
}

class RaikuApp extends StatelessWidget {
  const RaikuApp({super.key, required this.router});
  final GoRouter router;

  @override
  Widget build(BuildContext context) => I18nScope(
    notifier: app.i18n,
    child: ListenableBuilder(
      listenable: app.i18n,
      builder: (context, _) => MaterialApp.router(
        title: 'Raiku - Đọc truyện tranh online',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: Locale(app.i18n.locale),
        supportedLocales: const [
          Locale('vi'),
          Locale('en'),
          Locale('ja'),
          Locale('zh'),
        ],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
      ),
    ),
  );
}
