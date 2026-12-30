import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../core/nav.dart';
import '../core/theme.dart';
import '../services/services.dart';
import '../services/translation_service.dart';

/// Chữ thường dùng: Txt('...', size: 12, color: C.muted).
class Txt extends StatelessWidget {
  const Txt(
    this.text, {
    super.key,
    this.size,
    this.color,
    this.weight,
    this.lines,
    this.align,
    this.height,
    this.italic = false,
  });
  final String text;
  final double? size, height;
  final Color? color;
  final FontWeight? weight;
  final int? lines;
  final TextAlign? align;
  final bool italic;
  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: lines,
    overflow: lines == null ? null : TextOverflow.ellipsis,
    textAlign: align,
    style: TextStyle(
      fontSize: size,
      color: color,
      fontWeight: weight,
      height: height,
      fontStyle: italic ? FontStyle.italic : null,
    ),
  );
}

class PillButton extends StatelessWidget {
  const PillButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon,
    this.small = false,
    this.expand = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool small, expand;
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.disabled)
            ? C.pink(.45)
            : s.contains(WidgetState.hovered)
            ? C.sakura2
            : C.sakura,
      ),
      foregroundColor: const WidgetStatePropertyAll(C.onSakura),
      minimumSize: WidgetStatePropertyAll(
        Size(expand ? double.infinity : 0, small ? 38 : 44),
      ),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: small ? 15 : 23, vertical: 8),
      ),
      textStyle: WidgetStatePropertyAll(
        TextStyle(
          fontFamily: 'Poppins',
          fontFamilyFallback: fontFallback,
          fontWeight: FontWeight.w500,
          fontSize: small ? 12 : 14,
        ),
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    ),
  );
}

/// Nút chữ đơn giản, thay cho button không viền và link của bản web.
class LinkButton extends StatelessWidget {
  const LinkButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.color,
    this.size = 14,
    this.icon,
    this.padding = const EdgeInsets.symmetric(horizontal: 4),
    this.height = 40,
  });
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final double size, height;
  final IconData? icon;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final style = TextButton.styleFrom(
      foregroundColor: color,
      padding: padding,
      minimumSize: Size(0, height),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: TextStyle(
        fontFamily: 'Poppins',
        fontFamilyFallback: fontFallback,
        fontSize: size,
      ),
    );
    // Font đi kèm không có ký tự ↗ (máy hiện thành emoji) nên vẽ bằng icon.
    final external = label.endsWith(' ↗');
    final text = external
        ? Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 3,
            children: [
              Text(label.substring(0, label.length - 2)),
              Icon(Icons.north_east, size: size),
            ],
          )
        : Text(label);
    return icon == null
        ? TextButton(onPressed: onPressed, style: style, child: text)
        : TextButton.icon(
            onPressed: onPressed,
            style: style,
            icon: Icon(icon, size: size + 3),
            label: text,
          );
  }
}

class AppSelect<T> extends StatelessWidget {
  const AppSelect({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.label,
    this.size = 14,
    this.expanded = false,
    this.color = C.card,
    this.border = false,
  });
  final T value;
  final Map<T, String> items;
  final ValueChanged<T>? onChanged;
  final String? label;
  final double size;
  final bool expanded, border;
  final Color color;
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
        border: border ? Border.all(color: C.white(.12)) : null,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: items.containsKey(value) ? value : null,
          isExpanded: expanded,
          isDense: size <= 14,
          dropdownColor: C.card,
          borderRadius: BorderRadius.circular(8),
          iconEnabledColor: C.g400,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontFamilyFallback: fontFallback,
            fontSize: size,
            color: Colors.white,
          ),
          padding: EdgeInsets.symmetric(vertical: size < 14 ? 7 : 8),
          onChanged: onChanged == null ? null : (v) => onChanged!(v as T),
          items: [
            for (final e in items.entries)
              DropdownMenuItem(
                value: e.key,
                child: Text(e.value, overflow: TextOverflow.ellipsis),
              ),
          ],
        ),
      ),
    ),
  );
}

InputDecoration inputBox({
  String? hint,
  Color fill = C.page,
  double radius = 10,
  EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
  Widget? suffix,
}) {
  OutlineInputBorder line(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(radius),
    borderSide: BorderSide(color: color),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: C.g400),
    filled: true,
    fillColor: fill,
    isDense: true,
    counterText: '',
    contentPadding: padding,
    suffixIcon: suffix,
    enabledBorder: line(C.white(.12)),
    disabledBorder: line(C.white(.06)),
    focusedBorder: line(C.sakura),
    border: line(C.white(.12)),
  );
}

/// Quay một vòng liên tục; đứng yên khi hệ thống yêu cầu giảm chuyển động.
class Spin extends StatefulWidget {
  const Spin({super.key, required this.child, this.seconds = 3});
  final Widget child;
  final int seconds;
  @override
  State<Spin> createState() => _SpinState();
}

class _SpinState extends State<Spin> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.seconds),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context)
        ? _controller.stop()
        : _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RotationTransition(turns: _controller, child: widget.child);
}

/// Khối giữa trang cho trạng thái đang tải, trống hoặc lỗi.
class PageState extends StatelessWidget {
  const PageState({super.key, required this.children, this.factor = .6});
  PageState.loading(String message, {super.key, this.factor = .6})
    : children = [
        Spin(child: Image.asset('assets/images/sakura.png', width: 42)),
        Builder(builder: (context) => Txt(context.tr(message), color: C.muted)),
      ];
  final List<Widget> children;
  final double factor;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      minHeight: MediaQuery.sizeOf(context).height * factor,
      minWidth: double.infinity,
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 20,
      children: children,
    ),
  );
}

class Loader extends StatelessWidget {
  const Loader({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 80),
    child: Center(
      child: SizedBox.square(
        dimension: 40,
        child: CircularProgressIndicator(strokeWidth: 2, color: C.sakura),
      ),
    ),
  );
}

/// Trạng thái trống có hình minh họa, dùng ở tìm kiếm, theo dõi và lịch sử.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.hint,
    this.action,
    this.onAction,
  });
  final String title, hint;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 64),
    child: Center(
      child: Column(
        children: [
          Opacity(
            opacity: .5,
            child: SvgPicture.asset('assets/images/not_found.svg', width: 180),
          ),
          const SizedBox(height: 16),
          Txt(title, size: 18, color: C.g400, align: TextAlign.center),
          const SizedBox(height: 8),
          Txt(hint, size: 14, color: C.g500, align: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: 24),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: C.sakura,
              ),
              child: Text(action!),
            ),
          ],
        ],
      ),
    ),
  );
}

class Pager extends StatelessWidget {
  const Pager({
    super.key,
    required this.page,
    required this.pages,
    required this.onPage,
  });
  final int page, pages;
  final ValueChanged<int> onPage;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 24,
      children: [
        LinkButton(
          context.tr('Trang trước'),
          size: 14,
          onPressed: page <= 1 ? null : () => onPage(page - 1),
        ),
        Txt('$page/$pages'),
        LinkButton(
          context.tr('Trang sau'),
          size: 14,
          onPressed: page >= pages ? null : () => onPage(page + 1),
        ),
      ],
    ),
  );
}

/// Thanh chuyển giữa Yêu thích, Lịch sử và Đã tải xuống.
class LibraryNav extends StatelessWidget {
  const LibraryNav({super.key});
  @override
  Widget build(BuildContext context) {
    final path = context.location.path;
    Widget tab(String to, String label) {
      final active = path == to;
      return InkWell(
        onTap: active ? null : () => context.go(to),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                width: 2,
                color: active ? C.sakura : Colors.transparent,
              ),
            ),
          ),
          child: Txt(
            context.tr(label),
            size: 14,
            color: active ? C.sakura : null,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: C.white(.08))),
          ),
          child: Wrap(
            spacing: 20,
            children: [
              tab('/follow', 'Yêu thích'),
              tab('/history', 'Lịch sử'),
              tab('/offline', 'Đã tải xuống'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: app.library,
          builder: (context, _) =>
              Txt(context.tr(app.library.syncMessage), size: 12, color: C.g400),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

/// Cho phép kéo danh sách ngang bằng chuột trên máy tính.
class DragScroll extends StatelessWidget {
  const DragScroll({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ScrollConfiguration(
    behavior: ScrollConfiguration.of(context).copyWith(
      scrollbars: false,
      dragDevices: {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      },
    ),
    child: child,
  );
}
