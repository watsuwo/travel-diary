// 思い出の並べ方。
import 'models.dart';

/// 新しい思い出から並べる (同じ日なら、あとで作ったものを先に)。
List<Memory> newestFirst(Iterable<Memory> memories) =>
    [...memories]..sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
    });
