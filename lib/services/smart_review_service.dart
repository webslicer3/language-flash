import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/deck_word.dart';
import 'srs_service.dart';

/// Builds the "Due today" deck from FSRS due dates across all the user's
/// lists, and runs the one-time FSRS backfill for pre-FSRS words.
class SmartReviewService {
  SmartReviewService._();

  static const int deckSize = 20;

  /// Bump to re-run the backfill for everyone (it only touches words with
  /// no `due` field, so re-running is harmless).
  static const int _migrationVersion = 1;
  static String? _migratedUid;

  static CollectionReference<Map<String, dynamic>> _lists(String uid) =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('vocabLists');

  /// One-time, additive backfill: gives every word without a `due` field a
  /// new FSRS card (see [SrsService.backfillFields]). Never changes or
  /// removes existing fields. Idempotent, and skipped once the user doc
  /// records the migration.
  static Future<void> ensureMigrated() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || _migratedUid == uid) return;
    final userDoc = FirebaseFirestore.instance.collection('users').doc(uid);
    final user = await userDoc.get();
    if (((user.data()?['srsMigration'] as num?) ?? 0) >= _migrationVersion) {
      _migratedUid = uid;
      return;
    }

    final now = DateTime.now();
    var written = 0;
    final lists = await _lists(uid).get();
    for (final list in lists.docs) {
      final words = await list.reference.collection('words').get();
      final pending = words.docs.where((w) => w.data()['due'] == null).toList();
      for (var i = 0; i < pending.length; i += 400) {
        final batch = FirebaseFirestore.instance.batch();
        for (final w in pending.skip(i).take(400)) {
          batch.update(w.reference, SrsService.backfillFields(w.data(), now: now));
        }
        await batch.commit();
      }
      written += pending.length;
    }
    await userDoc.set(
      {'srsMigration': _migrationVersion},
      SetOptions(merge: true),
    );
    _migratedUid = uid;
    debugPrint('FSRS backfill: $written words given a schedule');
  }

  /// Words due now, most overdue first, across every list.
  static Future<List<DeckWord>> buildDeck({int size = deckSize}) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return [];
    await ensureMigrated();
    final now = Timestamp.now();
    final lists = await _lists(uid).get();

    final perList = await Future.wait(lists.docs.map((list) async {
      final data = list.data();
      final words = await list.reference
          .collection('words')
          .where('due', isLessThanOrEqualTo: now)
          .orderBy('due')
          .limit(size)
          .get();
      return words.docs.map((w) => DeckWord.fromDoc(
            w,
            ownerId: uid,
            listId: list.id,
            listTitle: data['title'] as String?,
            language: data['language'] as String?,
            languageCode: data['languageCode'] as String?,
          ));
    }));

    final all = perList.expand((w) => w).toList()
      ..sort((a, b) => a.dueMs.compareTo(b.dueMs));
    return all.take(size).toList();
  }

  /// How many words are due right now (count aggregation: ~1 read per list).
  static Future<int> dueCount() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 0;
    await ensureMigrated();
    final now = Timestamp.now();
    final lists = await _lists(uid).get();
    final counts = await Future.wait(lists.docs.map((list) async {
      final agg = await list.reference
          .collection('words')
          .where('due', isLessThanOrEqualTo: now)
          .count()
          .get();
      return agg.count ?? 0;
    }));
    return counts.fold<int>(0, (a, b) => a + b);
  }

  /// Words whose memory is stable for 3+ weeks.
  static Future<int> masteredCount() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 0;
    final lists = await _lists(uid).get();
    final counts = await Future.wait(lists.docs.map((list) async {
      final agg = await list.reference
          .collection('words')
          .where('srs.stability',
              isGreaterThanOrEqualTo: SrsService.masteredStabilityDays)
          .count()
          .get();
      return agg.count ?? 0;
    }));
    return counts.fold<int>(0, (a, b) => a + b);
  }
}
