import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../widgets/word_card.dart';
import '../widgets/inline_add_word.dart';
import '../widgets/csv_upload_modal.dart';
import 'flashcard_details_screen.dart';
import 'add_word_screen.dart';

enum WordSortOption {
  newestFirst,
  oldestFirst,
  alphabeticalAZ,
  alphabeticalZA,
  easiestFirst,
  hardestFirst,
}

extension WordSortOptionExtension on WordSortOption {
  String get displayName {
    switch (this) {
      case WordSortOption.newestFirst:
        return 'Newest';
      case WordSortOption.oldestFirst:
        return 'Oldest';
      case WordSortOption.alphabeticalAZ:
        return 'A to Z';
      case WordSortOption.alphabeticalZA:
        return 'Z to A';
      case WordSortOption.easiestFirst:
        return 'Easiest';
      case WordSortOption.hardestFirst:
        return 'Hardest';
    }
  }
}

class ListDetailsScreen extends StatefulWidget {
  final String listId;
  final String listTitle;

  const ListDetailsScreen({
    super.key,
    required this.listId,
    required this.listTitle,
  });

  @override
  State<ListDetailsScreen> createState() => _ListDetailsScreenState();
}

class _ListDetailsScreenState extends State<ListDetailsScreen> {
  bool _isAddingWord = false;
  bool _addMultiple = false;
  WordSortOption _currentSort = WordSortOption.newestFirst;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _addWordKey = GlobalKey();
  late Stream<QuerySnapshot<Map<String, dynamic>>> _wordsStream;
  final _formKey = GlobalKey();

  // For editing the list title
  bool _isEditingTitle = false;
  late String _listTitle;
  final TextEditingController _titleController = TextEditingController();
  bool _isUpdatingTitle = false;

  bool _isEditMode = false;
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, TextEditingController> _translationControllers = {};
  final Map<String, TextEditingController> _pastControllers = {};
  final Map<String, TextEditingController> _presentControllers = {};
  final Map<String, TextEditingController> _futureControllers = {};

  @override
  void initState() {
    super.initState();
    _wordsStream = _getFilteredQuery().snapshots();
    _listTitle = widget.listTitle;
    _titleController.text = _listTitle;
  }

  Query<Map<String, dynamic>> _getFilteredQuery() {
    final baseQuery = FirebaseFirestore.instance
        .collection('users')
        .doc(FirebaseAuth.instance.currentUser?.uid)
        .collection('vocabLists')
        .doc(widget.listId)
        .collection('words');

    switch (_currentSort) {
      case WordSortOption.newestFirst:
        return baseQuery.orderBy('createdAt', descending: false);
      case WordSortOption.oldestFirst:
        return baseQuery.orderBy('createdAt', descending: true);
      case WordSortOption.alphabeticalAZ:
        return baseQuery.orderBy('word', descending: false);
      case WordSortOption.alphabeticalZA:
        return baseQuery.orderBy('word', descending: true);
      case WordSortOption.easiestFirst:
        return baseQuery.orderBy('ease', descending: false);
      case WordSortOption.hardestFirst:
        return baseQuery.orderBy('ease', descending: true);
    }
  }

  void _scrollToBottom() {
    // Wait for the next frame to ensure the widget is laid out
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      
      final RenderBox? renderBox = _addWordKey.currentContext?.findRenderObject() as RenderBox?;
      if (renderBox == null) return;

      final position = renderBox.localToGlobal(Offset.zero);
      final scrollAmount = _scrollController.offset + position.dy - 
          MediaQuery.of(context).size.height + renderBox.size.height + 120;
      
      // Only scroll if we need to
      if (scrollAmount > _scrollController.offset) {
        _scrollController.animateTo(
          scrollAmount,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _titleController.dispose();
    // Dispose all controllers
    for (var controller in _controllers.values) {
      controller.dispose();
    }
    for (var controller in _translationControllers.values) {
      controller.dispose();
    }
    for (var controller in _pastControllers.values) {
      controller.dispose();
    }
    for (var controller in _presentControllers.values) {
      controller.dispose();
    }
    for (var controller in _futureControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _updateListTitle() async {
    final newTitle = _titleController.text.trim();
    if (newTitle.isEmpty || newTitle == _listTitle) {
      setState(() => _isEditingTitle = false);
      return;
    }
    setState(() => _isUpdatingTitle = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Not signed in');
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('vocabLists')
          .doc(widget.listId)
          .update({'title': newTitle});
      setState(() {
        _listTitle = newTitle;
        _isEditingTitle = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('List name updated')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error updating name: $e')),
      );
    } finally {
      setState(() => _isUpdatingTitle = false);
    }
  }

  Future<void> _updateWord(String wordId, String field, String value) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(FirebaseAuth.instance.currentUser?.uid)
          .collection('vocabLists')
          .doc(widget.listId)
          .collection('words')
          .doc(wordId)
          .update({field: value});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update word: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
        title: _isEditMode
            ? SizedBox(
                height: 40,
                child: TextField(
                  controller: _titleController,
                  autofocus: true,
                  enabled: !_isUpdatingTitle,
                  onSubmitted: (_) => _updateListTitle(),
                  onEditingComplete: _updateListTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 24),
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.symmetric(vertical: 0, horizontal: 8),
                    border: InputBorder.none,
                    filled: false,
                  ),
                ),
              )
            : Text(
                _listTitle,
                style: const TextStyle(color: Colors.white, fontSize: 24),
                overflow: TextOverflow.ellipsis,
              ),
        actions: [
          IconButton(
            icon: Icon(_isEditMode ? Icons.check : Icons.edit, color: Colors.white),
            tooltip: _isEditMode ? 'Save changes' : 'Edit list and words',
            onPressed: () async {
              if (_isEditMode) {
                // Save list title if changed
                if (_titleController.text.trim() != _listTitle) {
                  await _updateListTitle();
                }
                // Save all word edits (word, translation, participles)
                final wordsSnapshot = await FirebaseFirestore.instance
                    .collection('users')
                    .doc(FirebaseAuth.instance.currentUser?.uid)
                    .collection('vocabLists')
                    .doc(widget.listId)
                    .collection('words')
                    .get();
                final batch = FirebaseFirestore.instance.batch();
                int changedCount = 0;
                for (var doc in wordsSnapshot.docs) {
                  final wordId = doc.id;
                  final wordData = doc.data() as Map<String, dynamic>;
                  bool changed = false;
                  String norm(String? s) => (s ?? '').trim();
                  if (norm(_controllers[wordId]?.text) != norm(wordData['word'])) {
                    batch.update(doc.reference, {'word': _controllers[wordId]?.text.trim() ?? ''});
                    changed = true;
                  }
                  if (norm(_translationControllers[wordId]?.text) != norm(wordData['translation'])) {
                    batch.update(doc.reference, {'translation': _translationControllers[wordId]?.text.trim() ?? ''});
                    changed = true;
                  }
                  if ((wordData['isVerb'] ?? false)) {
                    if (norm(_pastControllers[wordId]?.text) != norm(wordData['past'])) {
                      batch.update(doc.reference, {'past': _pastControllers[wordId]?.text.trim() ?? ''});
                      changed = true;
                    }
                    if (norm(_presentControllers[wordId]?.text) != norm(wordData['present'])) {
                      batch.update(doc.reference, {'present': _presentControllers[wordId]?.text.trim() ?? ''});
                      changed = true;
                    }
                    if (norm(_futureControllers[wordId]?.text) != norm(wordData['future'])) {
                      batch.update(doc.reference, {'future': _futureControllers[wordId]?.text.trim() ?? ''});
                      changed = true;
                    }
                  }
                  if (changed) changedCount++;
                }
                await batch.commit();
                if (changedCount > 0 && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('$changedCount word${changedCount == 1 ? '' : 's'} updated successfully!')),
                  );
                }
              }
              setState(() {
                _isEditMode = !_isEditMode;
                if (!_isEditMode) {
                  // Clear all controllers when exiting edit mode
                  for (var controller in _controllers.values) {
                    controller.dispose();
                  }
                  _controllers.clear();
                  for (var controller in _translationControllers.values) {
                    controller.dispose();
                  }
                  _translationControllers.clear();
                  for (var controller in _pastControllers.values) {
                    controller.dispose();
                  }
                  _pastControllers.clear();
                  for (var controller in _presentControllers.values) {
                    controller.dispose();
                  }
                  _presentControllers.clear();
                  for (var controller in _futureControllers.values) {
                    controller.dispose();
                  }
                  _futureControllers.clear();
                } else {
                  _titleController.text = _listTitle;
                }
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Reset all word difficulties',
            onPressed: () async {
              if (_isEditMode) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please finish editing first')),
                );
                return;
              }
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Reset All Difficulties?'),
                  content: const Text('This will set all word hardness values to 10 (neutral). Are you sure?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Reset', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              );
              if (confirmed == true) {
                try {
                  final userId = FirebaseAuth.instance.currentUser?.uid;
                  final wordsSnapshot = await FirebaseFirestore.instance
                      .collection('users')
                      .doc(userId)
                      .collection('vocabLists')
                      .doc(widget.listId)
                      .collection('words')
                      .get();
                  final batch = FirebaseFirestore.instance.batch();
                  for (var doc in wordsSnapshot.docs) {
                    batch.update(doc.reference, {'hardness': 10});
                  }
                  await batch.commit();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('All word difficulties reset!')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to reset: $e'), backgroundColor: Colors.red),
                    );
                  }
                }
              }
            },
          ),
          IconButton(
            onPressed: () {
              if (_isEditMode) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please finish editing first')),
                );
                return;
              }
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (context) => CSVUploadModal(
                  listId: widget.listId,
                  onComplete: () {
                    Navigator.pop(context);
                    setState(() {
                      _wordsStream = _getFilteredQuery().snapshots();
                    });
                  },
                ),
              );
            },
            icon: const Icon(Icons.upload_file, color: Colors.white),
            tooltip: 'Import CSV',
          ),
        ],
        backgroundColor: Colors.blue,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _wordsStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final words = snapshot.data?.docs ?? [];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.blue.shade200,
                          width: 1,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: DropdownButton<WordSortOption>(
                          value: _currentSort,
                          underline: const SizedBox(),
                          icon: const Icon(Icons.sort),
                          onChanged: (WordSortOption? newValue) {
                            if (newValue != null) {
                              setState(() {
                                _currentSort = newValue;
                                _wordsStream = _getFilteredQuery().snapshots();
                              });
                            }
                          },
                          items: WordSortOption.values
                              .map<DropdownMenuItem<WordSortOption>>(
                                  (WordSortOption value) {
                                return DropdownMenuItem<WordSortOption>(
                                  value: value,
                                  child: Text(value.displayName),
                                );
                              }).toList(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    FilledButton.icon(
                      onPressed: () {
                        if (_isEditMode) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please finish editing first')),
                          );
                          return;
                        }
                        setState(() => _isAddingWord = true);
                        // Wait for the widget to be built before scrolling
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          _scrollToBottom();
                        });
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add Word'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: words.isEmpty && !_isAddingWord
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.book_outlined,
                              size: 64,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No words yet',
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Add your first word to get started',
                              style: TextStyle(
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: words.length + (_isAddingWord ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (_isAddingWord && index == words.length) {
                            return Column(
                              key: _addWordKey,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                InlineAddWord(
                                  key: _formKey,
                                  listId: widget.listId,
                                  onComplete: () => setState(() => _isAddingWord = false),
                                  addMultiple: _addMultiple,
                                  onWordAdded: () {
                                    if (_addMultiple) {
                                      _scrollToBottom();
                                    }
                                  },
                                ),
                                if (_isAddingWord) Padding(
                                  padding: const EdgeInsets.only(right: 16, top: 4),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Checkbox(
                                        value: _addMultiple,
                                        onChanged: (value) => setState(() {
                                          _addMultiple = value ?? false;
                                        }),
                                      ),
                                      Text(
                                        'add multiple',
                                        style: TextStyle(
                                          color: Colors.grey.shade600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }
                          final wordDoc = words[index];
                          final wordData = wordDoc.data() as Map<String, dynamic>;
                          final wordId = wordDoc.id;

                          // Initialize controllers if in edit mode
                          if (_isEditMode) {
                            _controllers[wordId] ??= TextEditingController(text: wordData['word'] ?? '');
                            _translationControllers[wordId] ??= TextEditingController(text: wordData['translation'] ?? '');
                            if (wordData['isVerb'] ?? false) {
                              _pastControllers[wordId] ??= TextEditingController(text: wordData['past'] ?? '');
                              _presentControllers[wordId] ??= TextEditingController(text: wordData['present'] ?? '');
                              _futureControllers[wordId] ??= TextEditingController(text: wordData['future'] ?? '');
                            }
                          }

                          return Dismissible(
                            key: Key(wordDoc.id),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20.0),
                              color: Colors.red,
                              child: const Icon(
                                Icons.delete,
                                color: Colors.white,
                              ),
                            ),
                            confirmDismiss: (direction) async {
                              return await showDialog(
                                context: context,
                                builder: (BuildContext context) {
                                  return AlertDialog(
                                    title: const Text("Confirm Delete"),
                                    content: Text(
                                      "Are you sure you want to delete '${wordData['word']}'?",
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.of(context).pop(false),
                                        child: const Text("CANCEL"),
                                      ),
                                      TextButton(
                                        onPressed: () => Navigator.of(context).pop(true),
                                        child: const Text(
                                          "DELETE",
                                          style: TextStyle(color: Colors.red),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              );
                            },
                            onDismissed: (direction) async {
                              try {
                                await FirebaseFirestore.instance
                                    .collection('users')
                                    .doc(FirebaseAuth.instance.currentUser?.uid)
                                    .collection('vocabLists')
                                    .doc(widget.listId)
                                    .collection('words')
                                    .doc(wordDoc.id)
                                    .delete();

                                if (!mounted) return;

                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text("'${wordData['word']}' deleted"),
                                    action: SnackBarAction(
                                      label: 'UNDO',
                                      onPressed: () async {
                                        if (!mounted) return;
                                        await FirebaseFirestore.instance
                                            .collection('users')
                                            .doc(FirebaseAuth.instance.currentUser?.uid)
                                            .collection('vocabLists')
                                            .doc(widget.listId)
                                            .collection('words')
                                            .doc(wordDoc.id)
                                            .set(wordData);
                                      },
                                    ),
                                  ),
                                );
                              } catch (e) {
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Error deleting word: $e'),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 8.0),
                              child: _isEditMode
                                ? Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(16.0),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                flex: 1,
                                                child: TextField(
                                                  controller: _controllers[wordId],
                                                  decoration: const InputDecoration(
                                                    border: InputBorder.none,
                                                    contentPadding: EdgeInsets.symmetric(horizontal: 8),
                                                    hintText: 'Word',
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 16),
                                              Expanded(
                                                flex: 1,
                                                child: TextField(
                                                  controller: _translationControllers[wordId],
                                                  decoration: const InputDecoration(
                                                    border: InputBorder.none,
                                                    contentPadding: EdgeInsets.symmetric(horizontal: 8),
                                                    hintText: 'Translation',
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (wordData['isVerb'] ?? false) ...[
                                            const SizedBox(height: 12),
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: TextField(
                                                    controller: _pastControllers[wordId],
                                                    decoration: const InputDecoration(
                                                      border: InputBorder.none,
                                                      contentPadding: EdgeInsets.symmetric(horizontal: 8),
                                                      hintText: 'Past',
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: TextField(
                                                    controller: _presentControllers[wordId],
                                                    decoration: const InputDecoration(
                                                      border: InputBorder.none,
                                                      contentPadding: EdgeInsets.symmetric(horizontal: 8),
                                                      hintText: 'Present',
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: TextField(
                                                    controller: _futureControllers[wordId],
                                                    decoration: const InputDecoration(
                                                      border: InputBorder.none,
                                                      contentPadding: EdgeInsets.symmetric(horizontal: 8),
                                                      hintText: 'Future',
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  )
                                : WordCard(
                                    wordId: wordDoc.id,
                                    listId: widget.listId,
                                    word: wordData,
                                  ),
                            ),
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    children: [
                      FilledButton.icon(
                        onPressed: () {
                          if (_isEditMode) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Please finish editing first')),
                            );
                            return;
                          }
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => FlashcardDetailsScreen(
                                listId: widget.listId,
                                listTitle: widget.listTitle,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.flip),
                        label: const Text(
                          'Review Flashcards',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          minimumSize: const Size(double.infinity, 0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () {
                          if (_isEditMode) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Please finish editing first')),
                            );
                            return;
                          }
                          // TODO: Implement quiz mode navigation
                        },
                        icon: const Icon(Icons.quiz),
                        label: const Text(
                          'Quiz Mode',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          minimumSize: const Size(double.infinity, 0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
} 