import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/icons.dart';
import '../core/nav.dart';
import '../core/theme.dart';
import '../models.dart';
import '../services/ai_service.dart';
import '../services/services.dart';
import '../services/translation_service.dart';
import 'common.dart';
import 'net_image.dart';

const _panel = Color(0xff14161b);

/// Mở hộp thoại gợi ý; chọn một truyện thì chuyển tới trang truyện đó.
Future<void> openAiRecommender(BuildContext context) async {
  final id = await showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: context.tr('Đóng'),
    barrierColor: const Color(0xb80a0c11),
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (_, _, _) => const _AiDialog(),
    transitionBuilder: (context, animation, _, child) {
      final curve = CurvedAnimation(
        parent: animation,
        curve: const Cubic(.32, .72, 0, 1),
      );
      return BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 8 * animation.value,
          sigmaY: 8 * animation.value,
        ),
        child: FadeTransition(
          opacity: curve,
          child: ScaleTransition(
            scale: Tween(begin: .97, end: 1.0).animate(curve),
            child: child,
          ),
        ),
      );
    },
  );
  if (id != null && context.mounted) context.open('/comic/$id');
}

/// Nút "AI" trên header; màn hình rất hẹp chỉ hiện ngôi sao.
class AiButton extends StatefulWidget {
  const AiButton({super.key});
  @override
  State<AiButton> createState() => _AiButtonState();
}

class _AiButtonState extends State<AiButton> {
  bool _open = false, _hover = false;

  Future<void> _tap() async {
    setState(() => _open = true);
    await openAiRecommender(context);
    if (mounted) setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) {
    final active = _open || _hover;
    final short = context.screenWidth < 360;
    final label = context.tr('Gợi ý truyện bằng AI');
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: _tap,
        child: Material(
          color: active ? C.pink(.1) : C.card,
          shape: StadiumBorder(
            side: BorderSide(color: active ? C.pink(.65) : C.white(.12)),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: _tap,
            onHover: (v) => setState(() => _hover = v),
            child: Container(
              height: 36,
              padding: EdgeInsets.symmetric(horizontal: short ? 9 : 13),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  const LineIcon(I.sparkles, size: 16, color: C.sakura),
                  if (!short)
                    Text(
                      'AI',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: .4,
                        color: active ? C.sakura : const Color(0xffe5e7eb),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AiDialog extends StatefulWidget {
  const _AiDialog();
  @override
  State<_AiDialog> createState() => _AiDialogState();
}

class _AiDialogState extends State<_AiDialog> {
  final _prompt = TextEditingController(text: app.ai.prompt);

  /// Câu mô tả giữ tiếng Việt vì server đối chiếu theo từ khóa tiếng Việt.
  late final _chips = [
    (
      context.tr('Hành động kịch tính'),
      'Mình thích truyện hành động kịch tính, chiến đấu mãn nhãn',
    ),
    (
      context.tr('Giả tưởng chữa lành'),
      'Tìm giúp mình bộ truyện giả tưởng nhẹ nhàng, sâu lắng và chữa lành',
    ),
    (
      context.tr('Hài hước học đường'),
      'Truyện hài hước, tình cảm học đường giải trí vui vẻ',
    ),
    (
      context.tr('Đã hoàn thành'),
      'Gợi ý những bộ truyện hay đã hoàn thành để mình đọc liền mạch',
    ),
    (
      context.tr('Thăng cấp hầm ngục'),
      'Truyện main bá đạo, thăng cấp vượt hầm ngục hoặc săn quái',
    ),
  ];

  @override
  void dispose() {
    if (!app.ai.loading) app.ai.prompt = _prompt.text;
    _prompt.dispose();
    super.dispose();
  }

  void _submit() => unawaited(app.ai.recommend(_prompt.text));

  @override
  Widget build(BuildContext context) => SafeArea(
    child: AnimatedPadding(
      duration: const Duration(milliseconds: 100),
      padding: MediaQuery.viewInsetsOf(context) + const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 680,
            maxHeight: MediaQuery.sizeOf(context).height * .86,
          ),
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: context.tr('Gợi ý truyện bằng AI'),
            child: Material(
              color: _panel,
              elevation: 24,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: C.white(.09)),
              ),
              child: ListenableBuilder(
                listenable: Listenable.merge([app.ai, _prompt]),
                builder: (context, _) => SingleChildScrollView(
                  primary: false,
                  padding: EdgeInsets.all(context.phone ? 16 : 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _content(context),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _content(BuildContext context) {
    final ai = app.ai;
    return [
      _header(context),
      const SizedBox(height: 16),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (final (label, prompt) in _chips) _chip(label, prompt)],
      ),
      const SizedBox(height: 14),
      _form(context),
      const SizedBox(height: 16),
      if (ai.error.isNotEmpty)
        Semantics(
          liveRegion: true,
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0x1ff87171),
              border: Border.all(color: const Color(0x4df87171)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Txt(context.tr(ai.error), size: 13, color: C.danger),
          ),
        ),
      if (ai.loading)
        const _Loading()
      else ...[
        if (ai.summary.isNotEmpty)
          Semantics(
            liveRegion: true,
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: C.card,
                border: Border.all(color: C.white(.07)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Txt(ai.summary, size: 13, color: const Color(0xffe5e7eb)),
            ),
          ),
        for (final pick in ai.picks) _PickCard(pick),
      ],
    ];
  }

  Widget _header(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: C.pink(.12),
          border: Border.all(color: C.pink(.24)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const LineIcon(I.sparkles, size: 20, color: C.sakura),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Txt(
              context.tr('Gợi ý truyện bằng AI'),
              size: 16.5,
              weight: FontWeight.w600,
            ),
            Txt(
              context.tr(
                'Mô tả thể loại hoặc tâm trạng bạn muốn đọc để AI lọc ra bộ truyện phù hợp nhất',
              ),
              size: 12.5,
              color: C.g400,
            ),
          ],
        ),
      ),
      IconButton(
        tooltip: context.tr('Đóng'),
        onPressed: () => Navigator.pop(context),
        style: IconButton.styleFrom(
          side: BorderSide(color: C.white(.08)),
          minimumSize: const Size.square(32),
          padding: EdgeInsets.zero,
        ),
        icon: const LineIcon(I.close, size: 16, stroke: 2, color: C.g400),
      ),
    ],
  );

  Widget _chip(String label, String prompt) {
    final active = _prompt.text == prompt;
    return Semantics(
      selected: active,
      child: OutlinedButton(
        onPressed: app.ai.loading
            ? null
            : () {
                _prompt.text = prompt;
                _submit();
              },
        style: OutlinedButton.styleFrom(
          foregroundColor: active ? C.sakura2 : C.g300,
          disabledForegroundColor: active ? C.sakura2 : C.g400,
          backgroundColor: active ? C.pink(.14) : C.card,
          side: BorderSide(color: active ? C.pink(.45) : C.white(.08)),
          shape: const StadiumBorder(),
          minimumSize: const Size(0, 32),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: const TextStyle(
            fontFamily: 'Poppins',
            fontFamilyFallback: fontFallback,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        child: Text(label),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final loading = app.ai.loading;
    final input = TextField(
      controller: _prompt,
      enabled: !loading,
      maxLength: AiService.maxLength,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => _submit(),
      style: const TextStyle(fontSize: 13.5),
      decoration: inputBox(
        hint: context.tr(
          'Ví dụ: Truyện hành động kịch tính, thế giới phép thuật hoặc đã hoàn thành...',
        ),
        radius: 30,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      ),
    );
    final button = PillButton(
      loading ? context.tr('Đang phân tích...') : context.tr('Tìm truyện'),
      onPressed: loading || _prompt.text.trim().isEmpty ? null : _submit,
    );
    return context.screenWidth <= 560
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [input, button],
          )
        : Row(
            spacing: 10,
            children: [
              Expanded(child: input),
              button,
            ],
          );
  }
}

class _PickCard extends StatelessWidget {
  const _PickCard(this.pick);
  final AiPick pick;

  @override
  Widget build(BuildContext context) {
    final m = pick.manga;
    final meta = [
      m.genres.isEmpty ? context.tr('Đa thể loại') : m.genres,
      context.tr(m.status),
      if (pick.latest case final n?)
        '${context.tr('Chương')} ${formatNumber(n)}',
    ].join(' • ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: C.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: C.white(.06)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.pop(context, m.id),
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Row(
              spacing: 14,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: NetImage(m.cover, width: 54, height: 74),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Row(
                        spacing: 8,
                        children: [
                          Expanded(
                            child: Txt(
                              m.title,
                              size: 14.5,
                              weight: FontWeight.w600,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: C.pink(.15),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Txt(
                              '${pick.score}% ${context.tr('phù hợp')}',
                              size: 11,
                              weight: FontWeight.w600,
                              color: C.sakura2,
                            ),
                          ),
                        ],
                      ),
                      Txt(meta, size: 11.5, color: C.g400),
                      Txt(pick.reason, size: 12.5, color: C.g300, height: 1.45),
                    ],
                  ),
                ),
                const LineIcon(I.chevron, size: 16, stroke: 2, color: C.g400),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    Widget bar(double width) => FractionallySizedBox(
      widthFactor: width,
      child: Container(
        height: 10,
        decoration: BoxDecoration(
          color: C.white(.06),
          borderRadius: BorderRadius.circular(5),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(
          minHeight: 2,
          color: C.sakura,
          backgroundColor: C.white(.08),
        ),
        const SizedBox(height: 10),
        Txt(
          context.tr('Đang đối chiếu sở thích với kho truyện của Raiku...'),
          size: 12.5,
          color: C.g400,
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < 3; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              spacing: 12,
              children: [
                Container(
                  width: 52,
                  height: 72,
                  decoration: BoxDecoration(
                    color: C.white(.06),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [bar(.38), bar(1), bar(.68)],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
