import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/icons.dart';
import '../core/nav.dart';
import '../core/theme.dart';
import '../models.dart';
import '../services/offline_service.dart';
import '../services/services.dart';
import '../services/translation_service.dart';
import '../widgets/app_page.dart';
import '../widgets/common.dart';
import '../widgets/manga_card.dart';
import '../widgets/net_image.dart';

Widget _title(Widget icon, String text) => Padding(
  padding: const EdgeInsets.only(bottom: 24),
  child: Row(
    spacing: 8,
    children: [
      icon,
      Flexible(child: Txt(text, size: 24, weight: FontWeight.w700)),
    ],
  ),
);

class FollowPage extends StatefulWidget {
  const FollowPage({super.key});
  @override
  State<FollowPage> createState() => _FollowPageState();
}

class _FollowPageState extends State<FollowPage> {
  List<Manga> _all = [];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _all = await app.manga.all();
    } on ApiException {
      _error = 'Không tải được thư viện. Vui lòng kiểm tra kết nối.';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app.library,
    builder: (context, _) {
      final list = [
        for (final m in _all)
          if (app.library.isFollowed(m.id)) m,
      ];
      return AppPage(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LibraryNav(),
                if (_error.isNotEmpty) Txt(context.tr(_error)),
                _title(
                  const Icon(Icons.favorite, color: C.sakura),
                  context.tr('Truyện yêu thích (Theo dõi)'),
                ),
                if (_loading) const Loader(),
                if (!_loading && _error.isEmpty && list.isEmpty)
                  EmptyState(
                    title: context.tr('Bạn chưa theo dõi truyện nào'),
                    hint: context.tr(
                      'Hãy bấm "Theo dõi" ở trang chi tiết truyện để lưu lại đây.',
                    ),
                    action: context.tr('Khám phá truyện ngay'),
                    onAction: () => context.go('/'),
                  ),
              ],
            ),
          ),
          MangaGrid(list),
        ],
      );
    },
  );
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app.library,
    builder: (context, _) {
      final items = app.library.history;
      return AppPage(
        maxWidth: 1152,
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LibraryNav(),
                _title(
                  const LineIcon(I.clock, stroke: 2, color: C.sakura),
                  context.tr('Lịch sử đọc truyện'),
                ),
                if (items.isEmpty)
                  EmptyState(
                    title: context.tr('Chưa có lịch sử đọc truyện nào'),
                    hint: context.tr(
                      'Những chương truyện bạn đọc sẽ tự động xuất hiện ở đây.',
                    ),
                    action: context.tr('Bắt đầu đọc truyện'),
                    onAction: () => context.go('/'),
                  ),
              ],
            ),
          ),
          SliverList.builder(
            itemCount: items.length,
            itemBuilder: (context, i) => _row(context, items[i]),
          ),
        ],
      );
    },
  );

  Widget _row(BuildContext context, HistoryItem item) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: C.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: C.white(.05)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.openChapter(item.mangaId, item.chapterId),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            spacing: context.phone ? 8 : 16,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: NetImage(item.coverUrl, width: 64, height: 80),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Txt(item.mangaTitle, weight: FontWeight.w600, lines: 1),
                    Txt(
                      '${context.tr('Đang đọc:')} ${item.chapterTitle}',
                      size: 14,
                      color: C.sakura,
                      lines: 1,
                    ),
                    Txt(
                      '${context.tr('Lần đọc gần nhất:')} ${formatDateTime(item.readAt)}',
                      size: 12,
                      color: C.g500,
                      lines: context.phone ? 2 : 1,
                    ),
                  ],
                ),
              ),
              LinkButton(
                context.tr('Xóa'),
                size: 12,
                color: C.g400,
                onPressed: () => app.library.removeHistory(item.mangaId),
              ),
              TextButton(
                onPressed: () =>
                    context.openChapter(item.mangaId, item.chapterId),
                style: TextButton.styleFrom(
                  backgroundColor: C.pink(.1),
                  foregroundColor: C.sakura,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: 'Poppins',
                    fontFamilyFallback: fontFallback,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Text('${context.tr('Đọc tiếp')} ›'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class OfflinePage extends StatefulWidget {
  const OfflinePage({super.key});
  @override
  State<OfflinePage> createState() => _OfflinePageState();
}

class _OfflinePageState extends State<OfflinePage> {
  String _error = '';

  Future<void> _remove(String key) async {
    try {
      await app.offline.remove(key);
    } catch (_) {
      if (mounted) setState(() => _error = 'Không xóa được bản tải.');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app.offline,
    builder: (context, _) {
      final items = app.offline.downloads;
      return AppPage(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LibraryNav(),
                Txt(context.tr('Truyện đã tải xuống'), size: 24),
                const SizedBox(height: 16),
                Txt(
                  kIsWeb
                      ? context.tr(
                          'Các chương được lưu trên thiết bị này. Xóa dữ liệu trình duyệt sẽ xóa các bản tải xuống.',
                        )
                      : context.tr(
                          'Các chương được lưu trên thiết bị này. Gỡ ứng dụng sẽ xóa các bản tải xuống.',
                        ),
                  size: 14,
                  color: C.g400,
                ),
                const SizedBox(height: 20),
                if (_error.isNotEmpty) Txt(context.tr(_error)),
                if (items.isEmpty)
                  PageState(
                    factor: .4,
                    children: [
                      Txt(
                        context.tr(
                          'Chưa tải chương nào. Mở cài đặt trình đọc để tải chương.',
                        ),
                        color: C.muted,
                        align: TextAlign.center,
                      ),
                    ],
                  ),
                for (final d in items) _row(context, d),
                if (kIsWeb) ...[
                  const SizedBox(height: 24),
                  Txt(
                    context.tr(
                      'Để mở lại ứng dụng khi hoàn toàn mất mạng, dùng bản production/PWA đã mở online ít nhất một lần.',
                    ),
                    size: 12,
                    color: C.g400,
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _row(BuildContext context, Download d) {
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Txt(d.manga.title),
        Txt(d.chapter.label, size: 12, color: C.muted),
        Txt(
          '${d.chapter.images.length} ${context.tr('trang')} · ${megabytes(d.bytes)} MB',
          size: 12,
          color: C.muted,
        ),
      ],
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 16,
      children: [
        PillButton(
          context.tr('Đọc'),
          onPressed: () =>
              context.openChapter(d.manga.id, d.chapter.id, offline: true),
        ),
        LinkButton(
          context.tr('Xóa bản tải'),
          size: 12,
          color: C.sakura,
          onPressed: () => _remove(d.key),
        ),
      ],
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: C.white(.08))),
      ),
      child: context.phone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [info, actions],
            )
          : Row(
              children: [
                Expanded(child: info),
                actions,
              ],
            ),
    );
  }
}
