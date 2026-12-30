import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../services/services.dart';
import '../services/translation_service.dart';
import '../widgets/app_page.dart';
import '../widgets/common.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String _network = '';

  Future<void> _check() async {
    setState(() => _network = 'Đang kiểm tra…');
    final watch = Stopwatch()..start();
    String result;
    try {
      await app.api.get('/health');
      result =
          'API và cơ sở dữ liệu hoạt động · ${watch.elapsedMilliseconds} ms';
    } on ApiException {
      result = 'Không kết nối được API. Kiểm tra mạng và dịch vụ Flask.';
    }
    if (mounted) setState(() => _network = result);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([app.settings, app.library, app.auth]),
    builder: (context, _) {
      final s = app.settings.value;
      Widget row(String label, Widget control) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: C.white(.06))),
        ),
        child: Row(
          spacing: 16,
          children: [
            Expanded(child: Txt(context.tr(label))),
            control,
          ],
        ),
      );
      Widget select(String label, String key, Map<String, String> items) => row(
        label,
        AppSelect(
          value: s.toJson()[key] as String,
          label: context.tr(label),
          items: {for (final e in items.entries) e.key: context.tr(e.value)},
          onChanged: (v) => app.settings.update({key: v}),
        ),
      );
      Widget check(String label, String key) => row(
        label,
        Checkbox(
          value: s.toJson()[key] as bool,
          semanticLabel: context.tr(label),
          onChanged: (v) => app.settings.update({key: v}),
        ),
      );
      Widget heading(String text) => Padding(
        padding: const EdgeInsets.only(top: 28, bottom: 12),
        child: Txt(context.tr(text), size: 18),
      );
      Widget note(String text) => text.isEmpty
          ? const SizedBox()
          : Txt(context.tr(text), size: 12, color: C.muted);
      Widget link(String label, VoidCallback onTap) => LinkButton(
        context.tr(label),
        size: 14,
        color: C.sakura,
        padding: EdgeInsets.zero,
        height: 48,
        onPressed: onTap,
      );
      void web(String url) =>
          launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      return AppPage(
        maxWidth: 720,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Txt(context.tr('Cài đặt'), size: 26),
                select('Ngôn ngữ', 'locale', const {
                  'vi': 'Tiếng Việt',
                  'en': 'English',
                  'ja': '日本語',
                  'zh': '简体中文',
                }),
                heading('Trình đọc mặc định'),
                select('Chế độ đọc', 'mode', const {
                  'vertical': 'Cuộn dọc',
                  'single': 'Từng trang',
                  'double': 'Hai trang',
                }),
                select('Hướng đọc', 'direction', const {
                  'ltr': 'Trái sang phải',
                  'rtl': 'Phải sang trái',
                }),
                check('Tự sang chương kế tiếp', 'autoNext'),
                check('Thông báo chương mới', 'notifications'),
                link('Khôi phục cài đặt mặc định', app.settings.reset),
                note(app.settings.message),
                heading('Thư viện và kết nối'),
                if (app.auth.isLoggedIn) ...[
                  link('Đồng bộ ngay', app.library.sync),
                  link(
                    'Nhập yêu thích/lịch sử của khách trên thiết bị',
                    app.library.importGuest,
                  ),
                  note(app.library.syncMessage),
                ],
                link('Kiểm tra kết nối API', _check),
                note(_network),
                link('Quản lý truyện offline ›', () => context.go('/offline')),
                link('Về Raiku ›', () => context.go('/about')),
                link(
                  'Điều khoản sử dụng ↗',
                  () => web('https://manga-raiku.github.io/term-of-use'),
                ),
                link(
                  'Chính sách riêng tư ↗',
                  () => web('https://manga-raiku.github.io/privacy-policy'),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});
  @override
  Widget build(BuildContext context) => AppPage(
    maxWidth: 768,
    slivers: [
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            Image.asset('assets/images/app_icon.png', width: 72),
            const Txt('Raiku', size: 30, color: C.sakura),
            Txt(
              context.tr(
                'Ứng dụng đọc truyện mã nguồn mở. Phiên bản Flutter sử dụng thư viện tập trung trên Flask và SQLite.',
              ),
            ),
            Txt(
              context.tr(
                'Truyện và hình ảnh trong bộ seed hiện tại phục vụ kiểm thử. Nội dung được quản lý bởi máy chủ thư viện.',
              ),
              color: C.g400,
            ),
            LinkButton(
              context.tr('Mã nguồn dự án Vue gốc ↗'),
              size: 14,
              color: C.sakura,
              padding: EdgeInsets.zero,
              onPressed: () => launchUrl(
                Uri.parse('https://github.com/manga-raiku/raiku-app'),
                mode: LaunchMode.externalApplication,
              ),
            ),
            LinkButton(
              context.tr('‹ Cài đặt'),
              size: 14,
              padding: EdgeInsets.zero,
              onPressed: () => context.go('/settings'),
            ),
          ],
        ),
      ),
    ],
  );
}

class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});
  @override
  Widget build(BuildContext context) => AppPage(
    slivers: [
      SliverToBoxAdapter(
        child: PageState(
          children: [
            SvgPicture.asset('assets/images/not_found.svg', width: 192),
            Txt('404 · ${context.tr('Không tìm thấy trang')}', size: 24),
            Txt(
              context.tr('Liên kết không tồn tại hoặc đã thay đổi.'),
              color: C.g400,
              align: TextAlign.center,
            ),
            PillButton(
              context.tr('Trang chủ'),
              onPressed: () => context.go('/'),
            ),
          ],
        ),
      ),
    ],
  );
}
