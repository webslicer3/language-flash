import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:languageflash/services/srs_service.dart';

/// Reviews [data] at [at] and returns the doc fields as they'd be stored.
Map<String, dynamic> review(Map<String, dynamic> data, Rating r, DateTime at) {
  final res = SrsService.schedule(data, r, now: at);
  return {...data, 'due': res.due, 'srs': res.srs, 'hardness': res.hardness};
}

Duration interval(Map<String, dynamic> d, DateTime from) =>
    (d['due'] as Timestamp).toDate().difference(from);

void main() {
  final t0 = DateTime.utc(2026, 11, 27, 9);

  test('new word rated Again comes back within minutes', () {
    final d = review({}, Rating.again, t0);
    expect(interval(d, t0), lessThan(const Duration(minutes: 15)));
    expect((d['srs'] as Map)['reps'], 1);
  });

  test('repeated Good ratings grow the interval', () {
    var d = <String, dynamic>{};
    var now = t0;
    final gaps = <Duration>[];
    for (var i = 0; i < 6; i++) {
      d = review(d, Rating.good, now);
      final gap = interval(d, now);
      gaps.add(gap);
      now = (d['due'] as Timestamp).toDate().toUtc();
    }
    // Once graduated to review (gap >= 1 day), each gap beats the last.
    final reviewGaps = gaps.where((g) => g.inHours >= 20).toList();
    expect(reviewGaps.length, greaterThanOrEqualTo(3));
    for (var i = 1; i < reviewGaps.length; i++) {
      expect(reviewGaps[i], greaterThan(reviewGaps[i - 1]));
    }
  });

  test('Easy schedules further out than Good, Good further than Hard', () {
    final base = review(review({}, Rating.good, t0), Rating.good,
        t0.add(const Duration(minutes: 10)));
    final at = (base['due'] as Timestamp).toDate().toUtc();
    final hard = interval(review(base, Rating.hard, at), at);
    final good = interval(review(base, Rating.good, at), at);
    final easy = interval(review(base, Rating.easy, at), at);
    expect(easy, greaterThan(good));
    expect(good, greaterThanOrEqualTo(hard));
  });

  test('forgetting a review card counts a lapse and shortens the interval', () {
    var d = <String, dynamic>{};
    var now = t0;
    for (var i = 0; i < 4; i++) {
      d = review(d, Rating.good, now);
      now = (d['due'] as Timestamp).toDate().toUtc();
    }
    final before = interval(review(d, Rating.good, now), now);
    final lapsed = review(d, Rating.again, now);
    expect((lapsed['srs'] as Map)['lapses'], 1);
    expect(interval(lapsed, now), lessThan(before));
    expect(lapsed['hardness'], greaterThan(d['hardness']));
  });

  test('hardness maps FSRS difficulty onto 0-20', () {
    expect(SrsService.hardnessFromDifficulty(null), 10);
    expect(SrsService.hardnessFromDifficulty(1), 0);
    expect(SrsService.hardnessFromDifficulty(10), 20);
  });

  test('backfill staggers hardest words to be due first', () {
    final hard = SrsService.backfillFields({'hardness': 18}, now: t0);
    final easy = SrsService.backfillFields({'hardness': 2}, now: t0);
    expect((hard['due'] as Timestamp).compareTo(easy['due'] as Timestamp), lessThan(0));
    expect((hard['srs'] as Map)['state'], 1);
  });

  test('first review carries over pre-FSRS hardness', () {
    final legacyHard = review({'hardness': 18}, Rating.again, t0);
    final fresh = review({'hardness': 10}, Rating.again, t0);
    expect(legacyHard['hardness'], greaterThan(fresh['hardness']));
    // Only the first review blends; later ones are pure FSRS.
    final again = SrsService.schedule(legacyHard, Rating.good,
        now: t0.add(const Duration(minutes: 5)));
    expect((again.srs['reps']), 2);
  });

  test('Firestore ints round-trip (stability stored as whole number)', () {
    final d = review({}, Rating.good, t0);
    (d['srs'] as Map)['stability'] = 3; // int, as Firestore may return
    expect(() => review(d, Rating.good, t0.add(const Duration(days: 3))),
        returnsNormally);
  });
}
