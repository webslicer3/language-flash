import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../widgets/vocab_list_card.dart';
import '../widgets/create_list_modal.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  // Map language names to flag emojis
  static const Map<String, String> _languageFlags = {
    'Dutch': '🇳🇱',
    'Greek': '🇬🇷',
    'Spanish': '🇪🇸',
    'French': '🇫🇷',
    'German': '🇩🇪',
    'Italian': '🇮🇹',
    'Portuguese': '🇵🇹',
    'Russian': '🇷🇺',
    'Japanese': '🇯🇵',
    'Korean': '🇰🇷',
    'Chinese': '🇨🇳',
    'English': '🇬🇧',
    'Arabic': '🇸🇦',
    'Turkish': '🇹🇷',
    'Polish': '🇵🇱',
    'Swedish': '🇸🇪',
    'Norwegian': '🇳🇴',
    'Finnish': '🇫🇮',
    'Danish': '🇩🇰',
    'Czech': '🇨🇿',
    'Hungarian': '🇭🇺',
    'Hebrew': '🇮🇱',
    'Hindi': '🇮🇳',
    'Bengali': '🇧🇩',
    'Urdu': '🇵🇰',
    'Thai': '🇹🇭',
    'Vietnamese': '🇻🇳',
    'Indonesian': '🇮🇩',
    'Malay': '🇲🇾',
    'Romanian': '🇷🇴',
    'Ukrainian': '🇺🇦',
    'Bulgarian': '🇧🇬',
    'Serbian': '🇷🇸',
    'Croatian': '🇭🇷',
    'Slovak': '🇸🇰',
    'Slovenian': '🇸🇮',
    'Estonian': '🇪🇪',
    'Latvian': '🇱🇻',
    'Lithuanian': '🇱🇹',
    'Filipino': '🇵🇭',
    'Swahili': '🇰🇪',
    'Persian': '🇮🇷',
    'Greek (Ancient)': '🏛️',
    'Esperanto': '🌍',
    'Welsh': '🏴',
    'Irish': '🇮🇪',
    'Scottish Gaelic': '🏴',
    'Basque': '🇪🇸',
    'Catalan': '🇪🇸',
    'Galician': '🇪🇸',
    'Icelandic': '🇮🇸',
    'Albanian': '🇦🇱',
    'Maltese': '🇲🇹',
    'Luxembourgish': '🇱🇺',
    'Macedonian': '🇲🇰',
    'Georgian': '🇬🇪',
    'Armenian': '🇦🇲',
    'Azerbaijani': '🇦🇿',
    'Kazakh': '🇰🇿',
    'Uzbek': '🇺🇿',
    'Mongolian': '🇲🇳',
    'Tatar': '🇷🇺',
    'Turkmen': '🇹🇲',
    'Kyrgyz': '🇰🇬',
    'Tajik': '🇹🇯',
    'Pashto': '🇦🇫',
    'Kurdish': '🇮🇶',
    'Somali': '🇸🇴',
    'Amharic': '🇪🇹',
    'Yoruba': '🇳🇬',
    'Igbo': '🇳🇬',
    'Hausa': '🇳🇬',
    'Zulu': '🇿🇦',
    'Xhosa': '🇿🇦',
    'Afrikaans': '🇿🇦',
    'Maori': '🇳🇿',
    'Samoan': '🇼🇸',
    'Tongan': '🇹🇴',
    'Fijian': '🇫🇯',
    'Hawaiian': '🇺🇸',
    'Tahitian': '🇵🇫',
    'Other': '🌐',
  };

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Vocab Lists',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w500)),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user?.uid)
            .collection('vocabLists')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          // Group lists by language
          final listsByLanguage = <String, List<DocumentSnapshot>>{};
          for (var doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            final language = data['language'] as String;
            listsByLanguage.putIfAbsent(language, () => []).add(doc);
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: listsByLanguage.length,
            itemBuilder: (context, index) {
              final language = listsByLanguage.keys.elementAt(index);
              final lists = listsByLanguage[language]!;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Text(
                      _languageFlags[language] != null
                          ? '$language ${_languageFlags[language]}'
                          : language,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  ...lists.map((doc) => Dismissible(
                        key: Key(doc.id),
                        direction: DismissDirection.endToStart,
                        confirmDismiss: (direction) async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Delete List'),
                              content: Text('Are you sure you want to delete "${doc['title']}"? This action cannot be undone.'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context, false),
                                  child: const Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.red,
                                  ),
                                  child: const Text('Delete'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed == true) {
                            try {
                              final user = FirebaseAuth.instance.currentUser;
                              if (user == null) return false;
                              final batch = FirebaseFirestore.instance.batch();
                              // Delete all words in the list
                              final wordsSnapshot = await FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(user.uid)
                                  .collection('vocabLists')
                                  .doc(doc.id)
                                  .collection('words')
                                  .get();
                              for (var wordDoc in wordsSnapshot.docs) {
                                batch.delete(wordDoc.reference);
                              }
                              // Delete the list itself
                              batch.delete(
                                FirebaseFirestore.instance
                                    .collection('users')
                                    .doc(user.uid)
                                    .collection('vocabLists')
                                    .doc(doc.id),
                              );
                              await batch.commit();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('List deleted successfully')),
                                );
                              }
                              return true;
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Error deleting list: $e')),
                                );
                              }
                              return false;
                            }
                          }
                          return false;
                        },
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          color: Colors.red,
                          child: const Icon(
                            Icons.delete_outline,
                            color: Colors.white,
                          ),
                        ),
                        child: VocabListCard(
                          listData: doc.data() as Map<String, dynamic>,
                          listId: doc.id,
                        ),
                      )),
                ],
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            builder: (context) => const CreateListModal(),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }
} 