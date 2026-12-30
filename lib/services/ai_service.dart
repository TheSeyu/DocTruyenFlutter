import 'package:flutter/foundation.dart';

import '../core/api.dart';
import '../models.dart';

/// Truyện được AI chọn kèm mức phù hợp và lý do.
class AiPick {
  AiPick.fromJson(Json j)
    : manga = Manga.fromJson(j),
      score = (j['match_score'] as num?)?.toInt() ?? 90,
      reason = j['reason']?.toString() ?? '',
      latest = j['latest_chapter_number'] as num?;
  final Manga manga;
  final int score;
  final String reason;
  final num? latest;
}

/// Gợi ý truyện theo mô tả. Kết quả được giữ lại khi đóng rồi mở lại hộp thoại.
class AiService extends ChangeNotifier {
  AiService(this.api);
  static const maxLength = 500;
  static const unreachable = 'Không thể kết nối AI lúc này. Vui lòng thử lại.';
  final Api api;

  String prompt = '', summary = '', error = '';
  bool loading = false;
  List<AiPick> picks = const [];

  Future<void> recommend(String text) async {
    prompt = text.trim();
    if (prompt.isEmpty || loading) return;
    loading = true;
    error = '';
    notifyListeners();
    try {
      final data = await api.post('/ai/recommend', {'prompt': prompt});
      summary = data['summary']?.toString() ?? '';
      picks = jsonList(data['recommendations']).map(AiPick.fromJson).toList();
    } on ApiException catch (e) {
      // 404 là server bản cũ, chưa có chức năng này.
      error = e.status == 404 ? unreachable : e.message ?? unreachable;
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
