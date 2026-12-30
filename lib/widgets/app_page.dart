import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/icons.dart';
import '../core/nav.dart';
import '../core/theme.dart';
import '../services/services.dart';
import '../services/translation_service.dart';
import 'ai_recommender.dart';
import 'common.dart';
import 'header.dart';

const headerHeight = 58.0;

/// Khung chung của mọi trang trừ trình đọc: header, menu trượt và thanh tab.
class AppPage extends StatefulWidget {
  const AppPage({
    super.key,
    required this.slivers,
    this.maxWidth = 1600,
    this.padding,
    this.bleed = false,
    this.account = false,
    this.overlay,
  });

  final List<Widget> slivers;
  final double maxWidth;

  /// Mặc định là khoảng cách của lớp .catalog-page trong CSS gốc.
  final EdgeInsets? padding;

  /// Nội dung chạy tràn viền dưới header, dùng cho trang chủ.
  final bool bleed;

  /// Trang tài khoản ẩn header và thanh tab trên màn hình nhỏ.
  final bool account;
  final Widget? overlay;

  @override
  State<AppPage> createState() => _AppPageState();
}

class _AppPageState extends State<AppPage> {
  bool _drawer = false;
  final _header = GlobalKey<HeaderState>();

  void _setDrawer(bool open) => setState(() => _drawer = open);

  void _escape() {
    _setDrawer(false);
    _header.currentState?.dismiss();
  }

  @override
  Widget build(BuildContext context) {
    final compact = context.compact;
    final safe = MediaQuery.paddingOf(context);
    final hideBars = widget.account && compact;
    final top = headerHeight + safe.top;
    final base =
        widget.padding ??
        (context.phone
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 20)
            : compact
            ? const EdgeInsets.symmetric(horizontal: 16, vertical: 22)
            : const EdgeInsets.fromLTRB(32, 28, 32, 48));
    final side = widget.bleed
        ? 0.0
        : ((context.screenWidth - widget.maxWidth) / 2).clamp(0.0, 9999.0);
    final content = CustomScrollView(
      primary: true,
      slivers: [
        SliverPadding(
          padding: (widget.bleed ? EdgeInsets.zero : base).add(
            EdgeInsets.fromLTRB(
              side + safe.left,
              widget.bleed ? 0 : (hideBars ? safe.top : top),
              side + safe.right,
              safe.bottom + (compact && !hideBars ? 64 : 0),
            ),
          ),
          sliver: SliverMainAxisGroup(slivers: widget.slivers),
        ),
      ],
    );
    return PopScope(
      canPop: !_drawer,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _setDrawer(false);
      },
      child: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): _escape},
        child: Focus(
          autofocus: true,
          child: Scaffold(
            body: Stack(
              children: [
                Positioned.fill(child: content),
                if (compact && !hideBars)
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _BottomTabs(),
                  ),
                if (!hideBars) ...[
                  Positioned.fill(
                    child: Header(
                      key: _header,
                      onMenu: () => _setDrawer(!_drawer),
                    ),
                  ),
                  if (_drawer)
                    Positioned.fill(
                      top: top,
                      child: GestureDetector(
                        onTap: () => _setDrawer(false),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                          child: const ColoredBox(color: Color(0x99000000)),
                        ),
                      ),
                    ),
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.ease,
                    top: top,
                    bottom: 0,
                    left: _drawer ? 0 : -260,
                    width: 250,
                    child: ExcludeFocus(
                      excluding: !_drawer,
                      child: ExcludeSemantics(
                        excluding: !_drawer,
                        child: _Sidebar(onClose: () => _setDrawer(false)),
                      ),
                    ),
                  ),
                ],
                if (widget.overlay != null)
                  Positioned.fill(child: widget.overlay!),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.onClose});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final path = context.location.path;
    Widget item(
      String to,
      String label, {
      String? icon,
      IconData? symbol,
      VoidCallback? onTap,
    }) {
      final active =
          onTap == null && (to == '/' ? path == '/' : path.startsWith(to));
      final color = active ? C.sakura : (icon == null ? Colors.white : C.g300);
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Material(
          color: active ? C.pink(.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            hoverColor: C.white(.05),
            onTap: () {
              onClose();
              if (onTap != null) return onTap();
              if (path != to) context.go(to);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  if (icon != null) LineIcon(icon, size: 20, color: color),
                  if (symbol != null) Icon(symbol, size: 20, color: color),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Txt(
                      context.tr(label),
                      size: 14,
                      color: color,
                      weight: icon == null ? null : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget link(String label, String url) => LinkButton(
      context.tr(label),
      size: 12,
      height: 30,
      color: C.g500,
      onPressed: () => launchUrl(Uri.parse(url)),
    );

    return Material(
      color: C.page,
      child: Container(
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: C.white(.05))),
        ),
        child: ListenableBuilder(
          listenable: app.auth,
          builder: (context, _) => ListView(
            primary: false,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
            children: [
              item('/', 'Trang chủ', icon: I.home),
              item('/genre', 'Thể loại', icon: I.grid),
              item('/trending', 'Truyện hot', icon: I.fire),
              item(
                '',
                'Gợi ý truyện AI',
                icon: I.sparkle,
                onTap: () => openAiRecommender(context),
              ),
              Container(
                height: 1,
                color: C.white(.1),
                margin: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
              ),
              item('/history', 'Lịch sử', icon: I.sideClock),
              item('/follow', 'Yêu thích', icon: I.sideHeart),
              item(
                '/offline',
                'Nội dung tải xuống',
                symbol: Icons.download_outlined,
              ),
              item('/settings', 'Cài đặt', symbol: Icons.settings_outlined),
              if (app.auth.user?.isStaff ?? false)
                item(
                  '/admin',
                  'Quản trị nội dung',
                  symbol: Icons.dashboard_customize_outlined,
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 28, 12, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    link('Về chúng tôi', 'https://github.com/manga-raiku'),
                    link(
                      'Liên hệ chúng tôi',
                      'mailto:contact@mangaraiku.eu.org',
                    ),
                    link('Tải ứng dụng', 'https://manga-raiku.github.io'),
                    link(
                      'Điều khoản sử dụng',
                      'https://manga-raiku.github.io/tems-of-use',
                    ),
                    link(
                      'Chính sách riêng tư',
                      'https://manga-raiku.github.io/privacy-police',
                    ),
                    link(
                      'Khiếu nại vi phạm',
                      'https://manga-raiku.github.io/disclaimer',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomTabs extends StatelessWidget {
  const _BottomTabs();
  @override
  Widget build(BuildContext context) {
    final path = context.location.path;
    Widget tab(String to, String label, String icon) {
      final active = to == '/' ? path == '/' : path.startsWith(to);
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          child: InkResponse(
            onTap: () => path == to ? null : context.go(to),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: active ? C.pink(.1) : null,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: LineIcon(
                    icon,
                    stroke: 1.6,
                    color: active ? C.sakura : const Color(0xff999999),
                  ),
                ),
                const SizedBox(height: 3),
                Txt(
                  context.tr(label),
                  size: 11,
                  lines: 1,
                  color: active ? Colors.white : const Color(0xff999999),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: C.page.withValues(alpha: .96),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              4,
              5,
              4,
              5 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Row(
              children: [
                tab('/', 'Trang chủ', I.tabHome),
                tab('/genre', 'Thể loại', I.tabGrid),
                tab('/follow', 'Thư viện', I.tabLibrary),
                tab('/account', 'Tôi', I.tabUser),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
