import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fsrs/fsrs.dart' as fsrs;

/// The four review ratings. Swipe mapping: down = again, left = hard,
/// up = good, right = easy. Quiz: wrong = again, right = good.
enum Rating { again, hard, good, easy }

extension RatingX on Rating {
  String get label => switch (this) {
        Rating.again => 'Again',
        Rating.hard => 'Hard',
        Rating.good => 'Good',
        Rating.easy => 'Easy',
      };

  /// Only "again" counts as a miss; hard/good/easy were all recalled.
  bool get recalled => this != Rating.again;

  fsrs.Rating get _fsrs => switch (this) {
        Rating.again => fsrs.Rating.again,
        Rating.hard => fsrs.Rating.hard,
        Rating.good => fsrs.Rating.good,
        Rating.easy => fsrs.Rating.easy,
      };
}

/// Result of scheduling one review: the fields to write to the word doc.
class SrsResult {
  final Timestamp due;
  final Map<String, dynamic> srs;
  final double hardness;
  const SrsResult({required this.due, required this.srs, required this.hardness});
}

/// FSRS spaced-repetition scheduling (open-spaced-repetition/dart-fsrs).
///
/// Per-word Firestore fields:
///   due:  Timestamp, top level so "what's due" is a cheap indexed query
///   srs:  {state, step, stability, difficulty, lastReview, reps, lapses}
///   hardness: legacy 0-20 score, now derived from FSRS difficulty so
///             existing sorts and screens keep working.
class SrsService {
  SrsService._();

  /// A word counts as "mastered" once its memory stability (days until
  /// recall probability drops to 90%) reaches three weeks.
  static const double masteredStabilityDays = 21;

  static final fsrs.Scheduler _scheduler = fsrs.Scheduler(
    desiredRetention: 0.9,
    maximumInterval: 365,
  );

  /// Rebuilds the FSRS card from a word's data. Words without `srs` (not yet
  /// migrated, or brand new) start as new learning cards.
  static fsrs.Card cardFrom(Map<String, dynamic> data, {DateTime? now}) {
    final srs = data['srs'];
    final dueTs = data['due'];
    final nowUtc = (now ?? DateTime.now()).toUtc();
    final due = dueTs is Timestamp ? dueTs.toDate().toUtc() : nowUtc;
    if (srs is! Map) {
      return fsrs.Card(cardId: 0, due: due);
    }
    final lastReview = srs['lastReview'];
    return fsrs.Card(
      cardId: 0,
      state: fsrs.State.fromValue((srs['state'] as num?)?.toInt() ?? 1),
      step: (srs['step'] as num?)?.toInt(),
      stability: (srs['stability'] as num?)?.toDouble(),
      difficulty: (srs['difficulty'] as num?)?.toDouble(),
      due: due,
      lastReview: lastReview is Timestamp ? lastReview.toDate().toUtc() : null,
    );
  }

  /// Pure scheduling: no Firestore writes, safe to unit-test.
  static SrsResult schedule(
    Map<String, dynamic> data,
    Rating rating, {
    DateTime? now,
  }) {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    final before = cardFrom(data, now: nowUtc);
    final (:card, reviewLog: _) =
        _scheduler.reviewCard(before, rating._fsrs, reviewDateTime: nowUtc);

    final old = data['srs'] is Map ? data['srs'] as Map : const {};
    final priorReps = (old['reps'] as num?)?.toInt() ?? 0;

    // First FSRS review of a word with pre-FSRS history: FSRS would start
    // from scratch, so blend its initial difficulty with the old hardness
    // (10 = untouched default, nothing to carry over).
    final legacy = (data['hardness'] as num?)?.toDouble();
    if (priorReps == 0 && legacy != null && legacy != 10 && card.difficulty != null) {
      final legacyD = 1 + legacy.clamp(0, 20) / 20 * 9;
      card.difficulty = ((card.difficulty! + legacyD) / 2).clamp(1.0, 10.0);
    }

    final reps = priorReps + 1;
    final lapsed =
        rating == Rating.again && before.state == fsrs.State.review;
    final lapses = ((old['lapses'] as num?)?.toInt() ?? 0) + (lapsed ? 1 : 0);

    return SrsResult(
      due: Timestamp.fromDate(card.due),
      hardness: hardnessFromDifficulty(card.difficulty),
      srs: {
        'state': card.state.value,
        'step': card.step,
        'stability': card.stability,
        'difficulty': card.difficulty,
        'lastReview': Timestamp.fromDate(card.lastReview ?? nowUtc),
        'reps': reps,
        'lapses': lapses,
      },
    );
  }

  /// FSRS difficulty runs 1 (easiest) to 10 (hardest); map onto the app's
  /// legacy 0-20 hardness scale.
  static double hardnessFromDifficulty(double? difficulty) {
    if (difficulty == null) return 10;
    final h = (difficulty - 1) / 9 * 20;
    return (h.clamp(0, 20) * 10).roundToDouble() / 10;
  }

  /// Fields for a newly created word: a new card, due immediately.
  static Map<String, dynamic> newWordFields() => {
        'due': FieldValue.serverTimestamp(),
        'srs': {'state': 1, 'step': 0, 'reps': 0, 'lapses': 0},
      };

  /// Backfill fields for an existing word that predates FSRS. It becomes a
  /// new card, due now, staggered by its old hardness so the words you
  /// found hardest come up first.
  static Map<String, dynamic> backfillFields(
    Map<String, dynamic> data, {
    DateTime? now,
  }) {
    final hardness = ((data['hardness'] ?? 10) as num).toDouble();
    final base = now ?? DateTime.now();
    return {
      'due': Timestamp.fromDate(
        base.subtract(Duration(minutes: (hardness * 10).round())),
      ),
      'srs': {'state': 1, 'step': 0, 'reps': 0, 'lapses': 0},
    };
  }

  /// Due time in ms, with the same hardness-staggered fallback for words
  /// that haven't been migrated yet.
  static int dueMs(Map<String, dynamic> data) {
    final due = data['due'];
    if (due is Timestamp) return due.millisecondsSinceEpoch;
    final hardness = ((data['hardness'] ?? 10) as num).toDouble();
    return DateTime.now().millisecondsSinceEpoch -
        (hardness * 10 * 60000).round();
  }
}
