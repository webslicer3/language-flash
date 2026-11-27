import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/srs_service.dart';

/// A light, locally mutable word used by the flashcard deck.
///
/// Carries its own owner/list path so a deck can mix words from several lists
/// (Daily Smart Review) and each rating persists to the word's own document.
class DeckWord {
  final String id;
  final String ownerId;
  final String listId;
  final String? listTitle;
  final String? language;
  final String? languageCode;

  /// Mutable copy of the Firestore data; ratings update `hardness` here so the
  /// deck never has to re-fetch.
  final Map<String, dynamic> data;

  DeckWord({
    required this.id,
    required this.ownerId,
    required this.listId,
    required this.data,
    this.listTitle,
    this.language,
    this.languageCode,
  });

  factory DeckWord.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    required String ownerId,
    required String listId,
    String? listTitle,
    String? language,
    String? languageCode,
  }) =>
      DeckWord(
        id: doc.id,
        ownerId: ownerId,
        listId: listId,
        data: Map<String, dynamic>.from(doc.data() ?? const {}),
        listTitle: listTitle,
        language: language,
        languageCode: languageCode,
      );

  DocumentReference<Map<String, dynamic>> get ref => FirebaseFirestore.instance
      .collection('users')
      .doc(ownerId)
      .collection('vocabLists')
      .doc(listId)
      .collection('words')
      .doc(id);

  double get hardness => ((data['hardness'] ?? 0) as num).toDouble();
  set hardness(double v) => data['hardness'] = v;

  int get createdAtMs => (data['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
  int get lastReviewedMs => (data['lastReviewed'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;

  /// FSRS due time (falls back to a hardness-staggered "now" pre-migration).
  int get dueMs => SrsService.dueMs(data);

  /// Unique across lists (word ids are only unique within a list).
  String get deckKey => '$ownerId/$listId/$id';
}
