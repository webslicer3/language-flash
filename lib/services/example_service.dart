import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import '../models/deck_word.dart';
import '../utils/word_fields.dart';

class ExampleUnavailable implements Exception {
  final String message;
  const ExampleUnavailable(this.message);
  @override
  String toString() => message;
}

class WordExample {
  final String sentence;
  final String translation;
  const WordExample(this.sentence, this.translation);
}

/// AI example sentences via the `generateExample` Cloud Function.
///
/// The function holds the OpenAI key server-side, enforces a per-user daily
/// quota, and keeps a global cache shared by all users, so each distinct
/// word+language is generated once ever. On top of that, the sentence is
/// cached on the word document so re-opening a card needs no call at all.
class ExampleService {
  ExampleService._();

  /// Returns the cached example if the word already has one.
  static WordExample? cached(DeckWord word) {
    final s = word.data['example'];
    final t = word.data['exampleTranslation'];
    if (s is String && s.isNotEmpty) {
      return WordExample(s, t is String ? t : '');
    }
    return null;
  }

  /// Cached example, or generate + persist one.
  static Future<WordExample> getOrCreate(DeckWord word) async {
    final hit = cached(word);
    if (hit != null) return hit;

    final target = wordTarget(word.data);
    final native = wordNative(word.data);
    final language = word.language ?? 'the target language';

    final Map<String, dynamic> data;
    try {
      final callable = FirebaseFunctions.instanceFor(region: 'europe-west1')
          .httpsCallable('generateExample');
      final result = await callable.call<Map<String, dynamic>>({
        'target': target,
        'native': native,
        'language': language,
      });
      data = result.data;
    } on FirebaseFunctionsException catch (e) {
      throw ExampleUnavailable(switch (e.code) {
        'resource-exhausted' =>
          e.message ?? 'Daily example limit reached. Try again tomorrow.',
        'unauthenticated' => 'Please sign in again to use examples.',
        _ => 'AI examples are unavailable right now. Try again later.',
      });
    } catch (_) {
      throw const ExampleUnavailable(
          'AI examples are unavailable right now. Try again later.');
    }

    final sentence = (data['example'] ?? '').toString().trim();
    final translation = (data['exampleTranslation'] ?? '').toString().trim();
    if (sentence.isEmpty) {
      throw const ExampleUnavailable('Empty example from AI. Try again.');
    }

    word.data['example'] = sentence;
    word.data['exampleTranslation'] = translation;
    // Cache on the word doc; un-awaited, the UI already has the result.
    word.ref
        .update({'example': sentence, 'exampleTranslation': translation})
        .catchError((Object e) => debugPrint('Caching example failed: $e'));
    return WordExample(sentence, translation);
  }
}
