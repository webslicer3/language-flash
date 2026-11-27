import 'package:flutter/material.dart';
import '../services/srs_service.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../models/languages.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'list_details_screen.dart';
import '../utils/word_fields.dart';
import '../theme/app_theme.dart';

class ListBuilderScreen extends StatefulWidget {
  const ListBuilderScreen({super.key});

  @override
  State<ListBuilderScreen> createState() => _ListBuilderScreenState();
}

class _ListBuilderScreenState extends State<ListBuilderScreen> {
  String? _selectedLanguage;
  final TextEditingController _topicController = TextEditingController();
  final List<Map<String, String>> _suggestedWords = [];
  bool _isLoading = false;
  final Set<String> _allGeneratedWords = {};

  Future<void> _generateWords() async {
    if (_selectedLanguage == null || _topicController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a language and enter a topic.')),
      );
      return;
    }
    setState(() => _isLoading = true);
    try {
      // Before generating, add all current words to the set of all generated words
      for (final w in _suggestedWords) {
        final target = wordTarget(w);
        if (target.isNotEmpty) {
          _allGeneratedWords.add(target.toLowerCase());
        }
      }
      // Keep only checked words
      final selectedWords = _suggestedWords.where((w) => w['selected'] == 'true').toList();
      // Prepare exclusion list for the AI prompt
      final excludeWords = _allGeneratedWords.toList();

      // Generation happens server-side (Cloud Function holds the API key and
      // enforces a per-user daily quota); the client never sees the key.
      final callable = FirebaseFunctions.instanceFor(region: 'europe-west1')
          .httpsCallable('generateVocabList');
      final result = await callable.call<Map<String, dynamic>>({
        'language': _selectedLanguage!,
        'topic': _topicController.text.trim(),
        'excludeWords': excludeWords,
      });
      final List<Map<String, dynamic>> words =
          List<Map<String, dynamic>>.from(
        (result.data['words'] as List? ?? const [])
            .map((w) => Map<String, dynamic>.from(w as Map)),
      );
      setState(() {
        // Add new words (all start as checked)
        selectedWords.addAll(words.map((w) => {
          'target': w['target']?.toString() ?? w['word']?.toString() ?? '',
          'native': w['native']?.toString() ?? w['translation']?.toString() ?? '',
          'selected': 'true',
        }));
        // Update the list with the combined words
        _suggestedWords.clear();
        _suggestedWords.addAll(selectedWords);
      });
    } on FirebaseFunctionsException catch (e) {
      debugPrint('Generation failed: ${e.code} ${e.message}');
      if (!mounted) return;
      final message = switch (e.code) {
        'resource-exhausted' =>
          e.message ?? 'Daily AI limit reached. Try again tomorrow.',
        'unauthenticated' => 'Please sign in again to generate words.',
        _ => 'Word generation failed. Please try again.',
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppTheme.coral),
      );
    } catch (e, stackTrace) {
      debugPrint('Error generating words: $e');
      debugPrint('Stack trace: $stackTrace');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to generate words. Please try again.')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _saveListDialog() async {
    final TextEditingController _nameController = TextEditingController(text: _topicController.text);
    String? _dialogLanguage = _selectedLanguage;
    bool isSaving = false;
    String? errorMessage;
    final result = await showDialog<DocumentReference>(
      context: context,
      barrierDismissible: !isSaving,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Save List'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'List Name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        errorMessage!,
                        style: const TextStyle(color: AppTheme.coral, fontSize: 14),
                      ),
                    ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: _dialogLanguage,
                    decoration: const InputDecoration(
                      labelText: 'Language',
                      border: OutlineInputBorder(),
                    ),
                    items: supportedLanguages.keys
                        .map((lang) => DropdownMenuItem(value: lang, child: Text(lang)))
                        .toList(),
                    onChanged: null,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(null),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (_nameController.text.trim().isEmpty || _dialogLanguage == null) {
                            setState(() {
                              errorMessage = 'Please enter a name and select a language.';
                            });
                            return;
                          }
                          setState(() {
                            isSaving = true;
                            errorMessage = null;
                          });
                          final user = FirebaseAuth.instance.currentUser;
                          if (user == null) {
                            setState(() {
                              isSaving = false;
                              errorMessage = 'You must be logged in to save lists.';
                            });
                            return;
                          }
                          // Check for duplicate list name in the same language
                          final trimmedName = _nameController.text.trim();
                          final existing = await FirebaseFirestore.instance
                              .collection('users')
                              .doc(user.uid)
                              .collection('vocabLists')
                              .where('language', isEqualTo: _dialogLanguage)
                              .where('title', isEqualTo: trimmedName)
                              .get();
                          if (existing.docs.isNotEmpty) {
                            setState(() {
                              isSaving = false;
                              errorMessage = 'A list with this name already exists for this language. Please choose a different name.';
                            });
                            return;
                          }
                          final listRef = await _saveList(_nameController.text.trim(), _dialogLanguage!);
                          if (context.mounted && listRef != null) {
                            Navigator.of(context).pop(listRef);
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Save'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.mint,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (result is DocumentReference) {
      // After modal closes, navigate to the new list and reset builder
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => ListDetailsScreen(
              listId: result.id,
              listTitle: _nameController.text.trim(),
            ),
          ),
        );
        setState(() {
          _topicController.clear();
          _suggestedWords.clear();
          _selectedLanguage = null;
        });
      }
    }
  }

  Future<DocumentReference?> _saveList(String name, String language) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You must be logged in to save lists.')),
      );
      return null;
    }
    // Load user's default privacy
    String privacy = 'private';
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    if (userDoc.exists) {
      privacy = (userDoc.data()?['defaultPrivacy'] ?? 'private').toString().toLowerCase();
      if (privacy != 'public' && privacy != 'friends') privacy = 'private';
    }
    // Check for duplicate list name in the same language
    final trimmedName = name.trim();
    final existing = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('vocabLists')
        .where('language', isEqualTo: language)
        .where('title', isEqualTo: trimmedName)
        .get();
    if (existing.docs.isNotEmpty) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A list with this name already exists for this language. Please choose a different name.')),
      );
      return null;
    }
    final selectedWords = _suggestedWords
        .where((w) => w['selected'] == 'true')
        .map((w) => wordFieldsPayload(
              target: wordTarget(w),
              native: wordNative(w),
            ))
        .toList();
    if (selectedWords.isEmpty) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No words selected to save.')),
      );
      return null;
    }
    try {
      // Get the highest position value for the selected language
      final positionSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('vocabLists')
          .where('language', isEqualTo: language)
          .orderBy('position', descending: true)
          .limit(1)
          .get();
      int position = 0;
      if (positionSnapshot.docs.isNotEmpty) {
        position = (positionSnapshot.docs.first.data()['position'] as int?) ?? 0;
        position += 1;
      }
      // 1. Add the list document
      final listRef = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('vocabLists')
          .add({
        'title': name,
        'language': language,
        'languageCode': supportedLanguages[language],
        'createdAt': FieldValue.serverTimestamp(),
        'position': position,
        'privacy': privacy,
      });

      // 2. Add each word as a document in the words subcollection
      final wordsCollection = listRef.collection('words');
      for (final word in selectedWords) {
        await wordsCollection.add({
          ...word,
          'createdAt': FieldValue.serverTimestamp(),
          'hardness': 10,
          ...SrsService.newWordFields(),
        });
      }

      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('List saved successfully!')),
      );

      return listRef;
    } catch (e) {
      debugPrint('Error saving list: $e');
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save list: $e')),
      );
      return null;
    }
  }

  @override
  void dispose() {
    _topicController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('List Builder'),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Build a Vocab List with AI',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: _selectedLanguage,
                    decoration: const InputDecoration(
                      labelText: 'Select Language',
                      border: OutlineInputBorder(),
                    ),
                    items: supportedLanguages.keys.map((lang) => DropdownMenuItem(value: lang, child: Text(lang))).toList(),
                    onChanged: (value) => setState(() => _selectedLanguage = value),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _topicController,
                    decoration: const InputDecoration(
                      labelText: 'Enter a topic (e.g. food, daily routine, verbs)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.auto_awesome),
                      label: _isLoading ? const Text('Generating...') : const Text('Generate Words'),
                      onPressed: _isLoading ? null : _generateWords,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.indigo,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (_isLoading)
                    const Center(child: CircularProgressIndicator())
                  else if (_suggestedWords.isEmpty)
                    Center(
                      child: Text(
                        'AI-suggested words will appear here.',
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
                      ),
                    )
                  else
                    Column(
                      children: [
                        for (int index = 0; index < _suggestedWords.length; index++)
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Card(
                              elevation: 1,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: Colors.grey.shade200,
                                  width: 1,
                                ),
                              ),
                              child: InkWell(
                                onTap: () {
                                  setState(() {
                                    final isSelected = _suggestedWords[index]['selected'] == 'true';
                                    _suggestedWords[index]['selected'] = !isSelected ? 'true' : 'false';
                                  });
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              wordTarget(_suggestedWords[index]),
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              wordNative(_suggestedWords[index]),
                                              style: TextStyle(
                                                fontSize: 14,
                                                color: Colors.grey.shade700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Checkbox(
                                        value: _suggestedWords[index]['selected'] == 'true',
                                        onChanged: (val) {
                                          setState(() {
                                            _suggestedWords[index]['selected'] = val == true ? 'true' : 'false';
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 80), // Add space for floating buttons
                ],
              ),
            ),
          ),
          if (_suggestedWords.isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                color: Colors.white.withOpacity(0.95),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _generateWords,
                        child: const Text('Generate More'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _saveListDialog,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.mint,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Save List'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}