// イベントの一覧を Firestore から読み、受け取る都道府県をペアの文書に書く (data/event_service.dart)。
import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/events.dart';
import 'event_service.dart';

class FirebaseEventService implements EventService {
  FirebaseEventService({required this._db});

  final FirebaseFirestore _db;

  Future<T> _guard<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on FirebaseException catch (e) {
      throw EventServiceException(e.code);
    }
  }

  @override
  Future<List<EventRegion>> regions() => _guard(() async {
    final snap = await _db.collection('eventFeeds').get();
    return [
      for (final d in snap.docs)
        EventRegion(
          id: d.id,
          name: d.data()['name'] as String? ?? d.id,
          nameEn: d.data()['nameEn'] as String? ?? '',
        ),
    ]..sort((a, b) => a.id.compareTo(b.id));
  });

  @override
  Stream<EventFeed?> watch(String regionId) => _db
      .doc('eventFeeds/$regionId')
      .snapshots()
      .map((s) => s.exists ? EventFeed.fromJson(regionId, s.data()!) : null);

  @override
  Future<void> setRegion({required String pairId, required String? regionId}) =>
      _guard(
        () => _db.doc('pairs/$pairId').update({
          'eventRegion': regionId ?? FieldValue.delete(),
        }),
      );
}
