import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/deck_word.dart';

/// Builds the Daily Smart Review deck: the user's hardest, stalest words
/// across all of their lists.
class SmartReviewService {
  SmartReviewService._();

  static const int deckSize = 20;

  static Future<List<DeckWord>> buildDeck({int size = deckSize}) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return [];
    final lists = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('vocabLists')
        .get();

    final perList = await Future.wait(lists.docs.map((list) async {
      final data = list.data();
      final words = await list.reference.collection('words').get();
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
      ..sort((a, b) {
        final h = b.hardness.compareTo(a.hardness);
        if (h != 0) return h;
        // Staleness: never/least recently reviewed first, then oldest words.
        final r = a.lastReviewedMs.compareTo(b.lastReviewedMs);
        if (r != 0) return r;
        return a.createdAtMs.compareTo(b.createdAtMs);
      });
    return all.take(size).toList();
  }
}
