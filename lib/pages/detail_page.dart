import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/nav.dart';
import '../core/theme.dart';
import '../models.dart';
import '../services/services.dart';
import '../services/translation_service.dart';
import '../widgets/app_page.dart';
import '../widgets/comments.dart';
import '../widgets/common.dart';
import '../widgets/net_image.dart';

class DetailPage extends StatefulWidget {
  const DetailPage(this.id, {super.key});
  final String id;
  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  Manga? _manga;
  bool _loading = true, _batch = false, _cancelled = false;
  final _selected = <String>{};
  String _filter = '', _downloadMessage = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      _manga = await app.manga.manga(widget.id);
    } on ApiException {
      _manga = null;
    }
    if (mounted) setState(() => _loading = false);
  }

  void _cancel() {
    _cancelled = true;
    if (_batch) app.offline.cancel();
  }

  Future<void> _downloadSelected() async {
    final manga = _manga!;
    if (_batch || app.offline.busy) return;
    _cancelled = false;
    final ids = [
      for (final c in manga.sortedChapters)
        if (_selected.contains(c.id)) c.id,
    ];
    var count = 0;
    var failure = '';
    for (final id in ids) {
      if (_cancelled) break;
      if (mounted) {
        setState(() {
          _batch = true;
          _downloadMessage = 'Đang tải chương ${count + 1}/${ids.length}';
        });
      }
      try {
        final chapter = await app.manga.chapter(manga.id, id);
        if (_cancelled || !await app.offline.download(manga, chapter)) break;
        count++;
      } on ApiException {
        failure = 'Không tải được chương. Vui lòng thử lại.';
        break;
      }
    }
    _batch = false;
    if (!mounted) return;
    setState(
      () => _downloadMessage =
          'Đã tải $count/${ids.length} chương. '
          '${failure.isEmpty ? app.offline.progress : failure}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final manga = _manga;
    if (manga == null) {
      return AppPage(
        slivers: [
          SliverToBoxAdapter(
            child: _loading
                ? PageState.loading('Đang tải truyện…')
                : PageState(
                    children: [
                      Txt(
                        context.tr('Không thể tải thông tin truyện'),
                        color: C.muted,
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
    final phone = context.phone;
    final q = _filter.toLowerCase().trim();
    final chapters = [
      for (final c in manga.chapters)
        if (q.isEmpty ||
            c.title.toLowerCase().contains(q) ||
            formatNumber(c.number).contains(q))
          c,
    ];
    return AppPage(
      maxWidth: double.infinity,
      padding: phone
          ? const EdgeInsets.fromLTRB(16, 20, 16, 40)
          : const EdgeInsets.fromLTRB(44, 32, 44, 60),
      slivers: [
        SliverToBoxAdapter(child: _heading(context, manga)),
        SliverToBoxAdapter(child: _chapterHeading(context, manga)),
        if (chapters.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Txt(
                context.tr('Không tìm thấy chương phù hợp.'),
                color: C.g400,
                align: TextAlign.center,
              ),
            ),
          ),
        SliverList.builder(
          itemCount: chapters.length,
          itemBuilder: (context, i) => _chapterRow(context, manga, chapters[i]),
        ),
        SliverToBoxAdapter(child: _downloads(context, manga)),
        SliverToBoxAdapter(
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Comments(manga.id),
            ),
          ),
        ),
      ],
    );
  }

  Widget _heading(BuildContext context, Manga manga) {
    final phone = context.phone;
    final poster = (context.screenWidth * .3).clamp(0.0, 240.0);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: phone ? -16 : -44,
          right: phone ? -16 : -44,
          top: phone ? -20 : -32,
          height: 420,
          child: IgnorePointer(
            child: Opacity(
              opacity: .14,
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black, Colors.transparent],
                ).createShader(r),
                child: ClipRect(
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(
                      sigmaX: 35,
                      sigmaY: 35,
                      tileMode: TileMode.clamp,
                    ),
                    child: NetImage(
                      manga.cover,
                      onError: (_) => const SizedBox(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: phone ? 14 : 28,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: NetImage(
                    manga.cover,
                    width: poster,
                    height: poster * 400 / 267,
                    label: manga.title,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt(manga.title, size: phone ? 22 : 28, height: 1.4),
                      SizedBox(height: phone ? 10 : 16),
                      Txt(
                        manga.author.isEmpty
                            ? context.tr('Đang cập nhật tác giả')
                            : manga.author,
                        size: phone ? 12 : 14,
                        color: const Color(0xffbbbbbb),
                      ),
                      SizedBox(height: phone ? 10 : 16),
                      Text.rich(
                        TextSpan(
                          style: TextStyle(
                            fontSize: phone ? 12 : 14,
                            color: C.sakura,
                          ),
                          children: [
                            TextSpan(text: manga.status),
                            TextSpan(
                              text:
                                  ' · ${manga.chapters.length} ${context.tr('chương')}',
                              style: const TextStyle(color: C.dim),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: phone ? 12 : 20),
                      Wrap(
                        spacing: phone ? 5 : 8,
                        runSpacing: phone ? 5 : 8,
                        children: [
                          for (final g in manga.genreList)
                            InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () => context.go(
                                Uri(
                                  path: '/genre',
                                  queryParameters: {'g': g},
                                ).toString(),
                              ),
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: phone ? 8 : 12,
                                  vertical: phone ? 3 : 4,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(color: C.white(.19)),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Txt(g, size: phone ? 10 : 12),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Txt(
                manga.description,
                size: phone ? 13 : 14,
                height: 1.8,
                color: const Color(0xffcccccc),
              ),
            ),
            const SizedBox(height: 24),
            ListenableBuilder(
              listenable: app.library,
              builder: (context, _) => _actions(context, manga),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ],
    );
  }

  Widget _actions(BuildContext context, Manga manga) {
    final last = app.library.lastRead(manga.id);
    final followed = app.library.isFollowed(manga.id);
    final first = manga.sortedChapters.firstOrNull;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        if (last != null)
          PillButton(
            '${context.tr('Đọc tiếp ·')} ${last.chapterTitle}',
            onPressed: () => context.openChapter(manga.id, last.chapterId),
          ),
        PillButton(
          context.tr('Đọc ngay'),
          icon: Icons.play_arrow_rounded,
          onPressed: first == null
              ? null
              : () => context.openChapter(manga.id, first.id),
        ),
        TextButton.icon(
          onPressed: () => app.library.toggleFollow(manga.id),
          icon: Icon(
            followed ? Icons.favorite : Icons.favorite_border,
            size: 18,
          ),
          label: Text(context.tr(followed ? 'Đã theo dõi' : 'Theo dõi')),
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 24),
            shape: const StadiumBorder(),
            backgroundColor: followed ? C.pink(.125) : C.white(.09),
            foregroundColor: followed ? C.sakura : Colors.white,
            textStyle: const TextStyle(
              fontFamily: 'Poppins',
              fontFamilyFallback: fontFallback,
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }

  Widget _chapterHeading(BuildContext context, Manga manga) {
    final title = Text.rich(
      TextSpan(
        text: context.tr('Danh sách chương'),
        style: const TextStyle(fontSize: 20),
        children: [
          TextSpan(
            text: ' (${manga.chapters.length})',
            style: const TextStyle(fontSize: 13, color: C.dim),
          ),
        ],
      ),
    );
    final field = TextField(
      onChanged: (v) => setState(() => _filter = v),
      style: const TextStyle(fontSize: 13),
      decoration: inputBox(
        hint: context.tr('Tìm số chương…'),
        fill: C.white(.035),
        radius: 24,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      ),
    );
    return Container(
      padding: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: C.white(.09))),
      ),
      child: context.phone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 16,
              children: [title, field],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                title,
                SizedBox(width: 220, child: field),
              ],
            ),
    );
  }

  Widget _chapterRow(BuildContext context, Manga manga, Chapter c) {
    final phone = context.phone;
    return InkWell(
      onTap: () => context.openChapter(manga.id, c.id),
      hoverColor: C.white(.03),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: C.white(.05))),
        ),
        child: Row(
          spacing: phone ? 10 : 20,
          children: [
            Expanded(child: Txt(context.tr(c.label), size: phone ? 12 : 14)),
            if (c.createdAt != null)
              Txt(formatDate(c.createdAt), size: phone ? 9 : 11, color: C.dim),
            Txt('›', size: phone ? 12 : 14),
          ],
        ),
      ),
    );
  }

  Widget _downloads(BuildContext context, Manga manga) => Container(
    margin: const EdgeInsets.symmetric(vertical: 32),
    decoration: BoxDecoration(
      color: C.card,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: ExpansionTile(
        title: Txt(context.tr('Tải nhiều chương để đọc offline')),
        shape: const Border(),
        maintainState: true,
        iconColor: Colors.white,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16,
            children: [
              for (final c in manga.chapters)
                InkWell(
                  onTap: () => _toggle(c.id),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        value: _selected.contains(c.id),
                        onChanged: (_) => _toggle(c.id),
                      ),
                      Txt('${context.tr('Chương')} ${formatNumber(c.number)}'),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: app.offline,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 16,
                  children: [
                    PillButton(
                      context.tr('Tải các chương đã chọn'),
                      onPressed: _selected.isEmpty || _batch || app.offline.busy
                          ? null
                          : _downloadSelected,
                    ),
                    if (_batch)
                      LinkButton(context.tr('Tạm dừng'), onPressed: _cancel),
                  ],
                ),
                const SizedBox(height: 12),
                Txt(context.tr(_downloadMessage), size: 14, color: C.sakura),
                if (_batch) Txt(context.tr(app.offline.progress), size: 12),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  void _toggle(String id) => setState(
    () => _selected.contains(id) ? _selected.remove(id) : _selected.add(id),
  );
}
