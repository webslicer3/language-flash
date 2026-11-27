import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/deck_word.dart';

enum Rating { hard, good, easy }

extension RatingX on Rating {
  String get label => switch (this) {
        Rating.hard => 'Hard',
        Rating.good => 'Good',
        Rating.easy => 'Easy',
      };

  /// Same hardness rules the app has always used.
  double apply(double old) => switch (this) {
        Rating.easy => (old - 1.0).clamp(0, 20).toDouble(),
        Rating.good => (old - 0.5).clamp(0, 20).toDouble(),
        Rating.hard => (old + 1.5).clamp(0, 20).toDouble(),
      };
}

/// Optimistic persistence for flashcard ratings, with write coalescing.
///
/// Per swipe we always write the word's hardness/lastReviewed. The streak
/// fields are coalesced: `activityDates` once per day, `dailyPracticeCounts`
/// in batches of [_practiceFlushEvery] (plus a [flush] on screen exit), and
/// each list's `lastAccessed` once per app session. This cuts Firestore
/// writes per review session by roughly two thirds versus writing all three
/// documents on every swipe.
class ReviewService {
  ReviewService._();

  static const int _practiceFlushEvery = 10;

  static String? _activityDateWritten;
  static int _pendingPracticeCount = 0;
  static final Set<String> _listsTouchedThisSession = <String>{};

  static String _today() {
    final now = DateTime.now();
    return "${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
  }

  /// Fire-and-forget. Returns immediately.
  static void recordReview(
    DeckWord word,
    double newHardness, {
    void Function(Object error)? onError,
  }) {
    final today = _today();
    _pendingPracticeCount++;

    final bool writeActivityDate = _activityDateWritten != today;
    final bool flushPractice =
        writeActivityDate || _pendingPracticeCount >= _practiceFlushEvery;
    final int practiceToFlush = flushPractice ? _pendingPracticeCount : 0;
    final bool writeLastAccessed =
        _listsTouchedThisSession.add('${word.ownerId}/${word.listId}');

    if (writeActivityDate) _activityDateWritten = today;
    if (flushPractice) _pendingPracticeCount = 0;

    WriteBatch build() {
      final db = FirebaseFirestore.instance;
      final userDoc = db.collection('users').doc(word.ownerId);
      final listDoc = userDoc.collection('vocabLists').doc(word.listId);
      final batch = db.batch()
        ..update(word.ref, {
          'hardness': newHardness,
          'lastReviewed': FieldValue.serverTimestamp(),
        });
      if (writeActivityDate || practiceToFlush > 0) {
        batch.set(
          userDoc,
          {
            if (writeActivityDate)
              'activityDates': FieldValue.arrayUnion([today]),
            if (practiceToFlush > 0)
              // Literal field name under set+merge, matching the original
              // implementation so existing streak readers keep working.
              'dailyPracticeCounts.$today': FieldValue.increment(practiceToFlush),
          },
          SetOptions(merge: true),
        );
      }
      if (writeLastAccessed) {
        batch.update(listDoc, {'lastAccessed': FieldValue.serverTimestamp()});
      }
      return batch;
    }

    build().commit().catchError((Object e) async {
      debugPrint('Review write failed, retrying: $e');
      await Future<void>.delayed(const Duration(seconds: 2));
      try {
        await build().commit();
      } catch (e2) {
        debugPrint('Review write failed after retry: $e2');
        onError?.call(e2);
      }
    });
  }

  /// Flush any batched practice counts. Call when leaving the review screen.
  static void flush(DeckWord lastWord) {
    if (_pendingPracticeCount == 0) return;
    final today = _today();
    final count = _pendingPracticeCount;
    _pendingPracticeCount = 0;
    FirebaseFirestore.instance
        .collection('users')
        .doc(lastWord.ownerId)
        .set(
          {'dailyPracticeCounts.$today': FieldValue.increment(count)},
          SetOptions(merge: true),
        )
        .catchError((Object e) => debugPrint('Practice flush failed: $e'));
  }
}
