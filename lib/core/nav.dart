import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

extension Nav on BuildContext {
  /// Địa chỉ của trang chứa widget; trang 404 không có GoRouterState riêng.
  Uri get location {
    try {
      return GoRouterState.of(this).uri;
    } on GoError {
      return GoRouter.of(this).routeInformationProvider.value.uri;
    }
  }

  /// Web cập nhật thanh địa chỉ; điện thoại xếp chồng trang để nút Back quay lại.
  void open(String location) => kIsWeb ? go(location) : push(location);

  /// Chuyển chương thay cho trang đang đọc, không chồng thêm lên.
  void pushReplacementOrGo(String location) =>
      kIsWeb || !canPop() ? go(location) : pushReplacement(location);
  void openChapter(String mangaId, String chapterId, {bool offline = false}) =>
      open(chapterPath(mangaId, chapterId, offline: offline));
}

String chapterPath(String mangaId, String chapterId, {bool offline = false}) =>
    '/comic/$mangaId/chap-$chapterId${offline ? '?offline=1' : ''}';
