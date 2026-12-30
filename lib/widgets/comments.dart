import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models.dart';
import '../services/services.dart';
import '../services/translation_service.dart';
import 'common.dart';
import 'net_image.dart';

/// Đánh giá sao và bình luận của một truyện.
class Comments extends StatefulWidget {
  const Comments(this.mangaId, {super.key});
  final String mangaId;
  @override
  State<Comments> createState() => _CommentsState();
}

class _CommentsState extends State<Comments> {
  final _body = TextEditingController(), _edit = TextEditingController();
  List<Comment> _items = [];
  int _total = 0, _pages = 0, _page = 1, _request = 0;
  bool _busy = false, _loading = true;
  String _error = '', _editing = '';
  Comment? _reply;
  ({num average, int count, int mine}) _rating = (
    average: 0,
    count: 0,
    mine: 0,
  );

  String get _base => '/manga/${widget.mangaId}';

  @override
  void initState() {
    super.initState();
    app.auth.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    app.auth.removeListener(_reload);
    _body.dispose();
    _edit.dispose();
    super.dispose();
  }

  void _reload() {
    _load(_page);
    _loadRating();
  }

  Future<void> _load(int page) async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = '';
      _page = page;
    });
    try {
      final r = await app.api.get('$_base/comments?page=$page', auth: true);
      if (!mounted || request != _request) return;
      setState(() {
        _items = jsonList(r['data']).map(Comment.fromJson).toList();
        _total = r['total'] as int;
        _pages = r['pages'] as int;
        _loading = false;
      });
    } on ApiException {
      if (!mounted || request != _request) return;
      setState(() {
        _error = 'Không tải được bình luận';
        _loading = false;
      });
    }
  }

  void _setRating(dynamic r) {
    if (!mounted) return;
    setState(
      () => _rating = (
        average: r['average'] as num,
        count: r['count'] as int,
        mine: r['mine'] as int? ?? 0,
      ),
    );
  }

  Future<void> _loadRating() async {
    try {
      _setRating(await app.api.get('$_base/rating', auth: true));
    } on ApiException {
      // Thiếu điểm đánh giá không ảnh hưởng phần còn lại.
    }
  }

  /// Chạy một thao tác và hiện lỗi của server nếu thất bại.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    var error = '';
    try {
      await action();
    } on ApiException catch (e) {
      error = e.message ?? 'Thao tác thất bại. Vui lòng thử lại.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (error.isNotEmpty) _error = error;
    });
  }

  Future<void> _send() => _run(() async {
    await app.api.post('$_base/comments', {
      'body': _body.text,
      'parent_id': _reply?.id,
    }, auth: true);
    if (!mounted) return;
    _body.clear();
    _reply = null;
    await _load(1);
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app.auth,
    builder: (context, _) {
      final user = app.auth.user, signedIn = app.auth.isLoggedIn;
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                text: context.tr('Bình luận'),
                style: const TextStyle(fontSize: 22),
                children: [
                  TextSpan(
                    text: ' ($_total)',
                    style: const TextStyle(fontSize: 17),
                  ),
                ],
              ),
            ),
            if (_error.isNotEmpty)
              Txt(context.tr(_error), size: 14, color: C.sakura),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Icon(Icons.star, size: 18, color: C.muted),
                  Txt(
                    ' ${formatNumber(_rating.average)}/5 · ${_rating.count} ${context.tr('đánh giá')}  ',
                    color: C.muted,
                  ),
                  for (var score = 1; score <= 5; score++)
                    IconButton(
                      tooltip: 'Đánh giá $score sao',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.star,
                        size: 20,
                        color: score <= _rating.mine ? C.sakura : C.muted,
                      ),
                      onPressed: signedIn
                          ? () => _run(
                              () async => _setRating(
                                await app.api.put('$_base/rating', {
                                  'score': score,
                                }),
                              ),
                            )
                          : null,
                    ),
                ],
              ),
            ),
            if (signedIn)
              _form(context)
            else
              Row(
                children: [
                  LinkButton(
                    context.tr('Đăng nhập'),
                    size: 14,
                    color: C.sakura,
                    onPressed: () => context.go('/account'),
                  ),
                  Flexible(child: Txt(context.tr('để bình luận và đánh giá.'))),
                ],
              ),
            if (_loading && _items.isEmpty)
              Txt(context.tr('Đang tải bình luận…')),
            if (!_loading && _items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Txt(
                  context.tr(
                    'Chưa có bình luận. Hãy là người đầu tiên chia sẻ.',
                  ),
                  color: C.g400,
                ),
              ),
            for (final c in _items) _comment(context, c, signedIn, user?.id),
            if (_pages > 1) Pager(page: _page, pages: _pages, onPage: _load),
          ],
        ),
      );
    },
  );

  Widget _area(TextEditingController controller, String hint) => TextField(
    controller: controller,
    minLines: 3,
    maxLines: 8,
    maxLength: 2000,
    decoration: inputBox(hint: hint, fill: C.card),
  );

  Widget _form(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (_reply case final reply?)
        Row(
          children: [
            Flexible(child: Txt('${context.tr('Đang trả lời')} ${reply.name}')),
            IconButton(
              tooltip: context.tr('Hủy'),
              icon: const Icon(Icons.close, size: 18),
              onPressed: () => setState(() => _reply = null),
            ),
          ],
        ),
      const SizedBox(height: 10),
      _area(_body, context.tr('Chia sẻ cảm nhận của bạn…')),
      const SizedBox(height: 10),
      ValueListenableBuilder(
        valueListenable: _body,
        builder: (context, value, _) => PillButton(
          context.tr(_busy ? 'Đang gửi…' : 'Gửi bình luận'),
          onPressed: _busy || value.text.trim().isEmpty ? null : _send,
        ),
      ),
    ],
  );

  Widget _comment(BuildContext context, Comment c, bool signedIn, String? me) {
    final mine = c.userId == me;
    Widget action(String label, VoidCallback? onPressed, {IconData? icon}) =>
        LinkButton(
          label,
          size: 12,
          color: C.muted,
          icon: icon,
          onPressed: onPressed,
        );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: C.white(.07))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          ClipOval(
            child: NetImage(
              c.avatarUrl.isEmpty ? '/assets/avatar_login.webp' : c.avatarUrl,
              width: 36,
              height: 36,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Txt(c.name, weight: FontWeight.w700),
                    Txt(formatDateTime(c.createdAt), size: 10, color: C.dim),
                  ],
                ),
                if (c.parentId != null)
                  Row(
                    spacing: 4,
                    children: [
                      const Icon(
                        Icons.subdirectory_arrow_right,
                        size: 13,
                        color: C.sakura,
                      ),
                      Txt(
                        context.tr('Trả lời bình luận'),
                        size: 11,
                        color: C.sakura,
                      ),
                    ],
                  ),
                const SizedBox(height: 8),
                Txt(c.body),
                Wrap(
                  spacing: 8,
                  children: [
                    action(
                      '${c.likes}',
                      icon: c.liked ? Icons.favorite : Icons.favorite_border,
                      signedIn
                          ? () => _run(() async {
                              await app.api.put('/comments/${c.id}/like', {
                                'liked': !c.liked,
                              });
                              if (mounted) await _load(_page);
                            })
                          : null,
                    ),
                    if (signedIn)
                      action(
                        context.tr('Trả lời'),
                        () => setState(() => _reply = c),
                      ),
                    if (mine)
                      action(
                        context.tr('Sửa'),
                        () => setState(() {
                          _editing = c.id;
                          _edit.text = c.body;
                        }),
                      ),
                    if (mine)
                      action(
                        context.tr('Xóa'),
                        () => _run(() async {
                          await app.api.delete('/comments/${c.id}');
                          if (mounted) await _load(_page);
                        }),
                      ),
                  ],
                ),
                if (_editing == c.id) ...[
                  _area(_edit, context.tr('Sửa bình luận')),
                  Row(
                    children: [
                      LinkButton(
                        context.tr('Lưu'),
                        color: C.sakura,
                        onPressed: () => _run(() async {
                          await app.api.put('/comments/${c.id}', {
                            'body': _edit.text,
                          });
                          if (!mounted) return;
                          _editing = '';
                          await _load(_page);
                        }),
                      ),
                      LinkButton(
                        context.tr('Hủy'),
                        onPressed: () => setState(() => _editing = ''),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
