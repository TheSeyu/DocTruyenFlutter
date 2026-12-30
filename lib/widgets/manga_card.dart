import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/nav.dart';
import '../core/theme.dart';
import '../models.dart';
import '../services/translation_service.dart';
import 'common.dart';
import 'net_image.dart';

class MangaCard extends StatefulWidget {
  const MangaCard(this.manga, {super.key});
  final Manga manga;
  @override
  State<MangaCard> createState() => _MangaCardState();
}

class _MangaCardState extends State<MangaCard> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final manga = widget.manga, phone = context.phone;
    final chapter = manga.latestChapter;
    final small = phone ? 9.0 : 11.0;
    return InkWell(
      onTap: () => context.open('/comic/${manga.id}'),
      onHover: (v) => setState(() => _hover = v),
      borderRadius: BorderRadius.circular(4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 267 / 400,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: ColoredBox(
                color: C.card,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: _hover ? 1.04 : 1,
                      duration: const Duration(milliseconds: 300),
                      child: LayoutBuilder(
                        builder: (_, box) => NetImage(
                          manga.cover,
                          width: box.maxWidth,
                          height: box.maxHeight,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      left: 0,
                      top: 8,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: const BoxDecoration(
                            color: Color(0xdd000000),
                            borderRadius: BorderRadius.horizontal(
                              left: Radius.circular(4),
                            ),
                          ),
                          child: Txt(
                            manga.status,
                            size: phone ? 9 : 10,
                            color: C.sakura2,
                            lines: 1,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: phone
                            ? const EdgeInsets.fromLTRB(5, 20, 5, 5)
                            : const EdgeInsets.fromLTRB(8, 25, 8, 8),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xcc000000)],
                          ),
                        ),
                        child: chapter == null
                            ? Txt(manga.author, size: small, lines: 1)
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Txt(
                                    '${context.tr('Chương')} ${formatNumber(chapter.number)}',
                                    size: small,
                                    lines: 1,
                                  ),
                                  Txt(
                                    formatDate(chapter.createdAt),
                                    size: small * .8,
                                    lines: 1,
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Txt(
            manga.title,
            size: phone ? 12 : 16,
            height: 1.4,
            lines: 2,
            color: _hover ? C.sakura : null,
          ),
        ],
      ),
    );
  }
}

class MangaGrid extends StatelessWidget {
  const MangaGrid(this.items, {super.key});
  final List<Manga> items;
  @override
  Widget build(BuildContext context) {
    final phone = context.phone;
    final columns = phone ? 3 : (context.compact ? 4 : 6);
    final gap = phone ? 12.0 : 20.0;
    final titleHeight =
        MediaQuery.textScalerOf(context).scale(phone ? 12 : 16) * 1.4 * 2 + 7;
    return SliverPadding(
      padding: EdgeInsets.symmetric(vertical: 8, horizontal: phone ? 2 : 10),
      sliver: SliverLayoutBuilder(
        builder: (context, box) {
          final width = (box.crossAxisExtent - gap * (columns - 1)) / columns;
          return SliverGrid.builder(
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: gap,
              mainAxisSpacing: phone ? 14 : 20,
              mainAxisExtent: width * 400 / 267 + titleHeight,
            ),
            itemBuilder: (_, i) => MangaCard(items[i]),
          );
        },
      ),
    );
  }
}
