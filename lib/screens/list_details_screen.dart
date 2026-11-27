import 'package:flutter/material.dart';
import '../services/srs_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../widgets/word_card.dart';
import '../widgets/inline_add_word.dart';
import '../widgets/csv_upload_modal.dart';
import '../widgets/quiz_options_modal.dart';
import '../widgets/copy_list_modal.dart';
import '../models/enums.dart';
import '../utils/word_fields.dart';
import 'flashcard_details_screen.dart';
import 'home_screen.dart';
import '../theme/app_theme.dart';

class ListDetailsScreen extends StatefulWidget {
  final String listId;
  final String listTitle;
  final String? userId;

  const ListDetailsScreen({
    super.key,
    required this.listId,
    required this.listTitle,
    this.userId,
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

  // For editing the list title and words
  bool _isEditingTitle = false;
  bool _isEditingWords = false;
  late String _listTitle;
  final TextEditingController _titleController = TextEditingController();
  bool _isUpdatingTitle = false;
  String _privacy = 'private';

  final Map<String, TextEditingController> _controllers = {};
  final Map<String, TextEditingController> _translationControllers = {};
  final Map<String, TextEditingController> _pastControllers = {};
  final Map<String, TextEditingController> _presentControllers = {};
  final Map<String, TextEditingController> _futureControllers = {};

  late String _currentUserId;
  final TextEditingController _searchController = TextEditingController();
  bool _isAdmin = false;
  bool _isListStarred = false;
  String? _listLanguage;
  String? _listLanguageCode;

  @override
  void initState() {
    super.initState();
    _currentUserId = widget.userId ?? FirebaseAuth.instance.currentUser!.uid;
    _wordsStream = _getFilteredQuery().snapshots();
    _listTitle = widget.listTitle;
    _titleController.text = _listTitle;
    _loadListPrivacy();
    _loadListLanguage();
    _checkAdminStatus();
    _checkListStarredStatus();
    _searchController.addListener(() {
      setState(() {});
    });
  }

  Future<void> _loadListPrivacy() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final ownerId = widget.userId ?? user.uid;
    print('[DEBUG] Loading privacy for userId: $ownerId, listId: ${widget.listId}');
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(ownerId)
        .collection('vocabLists')
        .doc(widget.listId)
        .get();
    if (doc.exists) {
      setState(() {
        _privacy = (doc.data()?['privacy'] ?? 'private') as String;
      });
    }
  }

  Future<void> _loadListLanguage() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final ownerId = widget.userId ?? user.uid;
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(ownerId)
        .collection('vocabLists')
        .doc(widget.listId)
        .get();
    if (doc.exists) {
      setState(() {
        _listLanguage = doc.data()?['language'] as String?;
        _listLanguageCode = doc.data()?['languageCode'] as String?;
      });
    }
  }

  Future<void> _checkAdminStatus() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      
      if (userDoc.exists) {
        final data = userDoc.data() as Map<String, dynamic>;
        setState(() {
          _isAdmin = (data['type'] == 'admin');
        });
      }
    } catch (e) {
      print('Error checking admin status: $e');
    }
  }

  Future<void> _checkListStarredStatus() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    
    try {
      final ownerId = widget.userId ?? user.uid;
      final listDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(ownerId)
          .collection('vocabLists')
          .doc(widget.listId)
          .get();
      
      if (listDoc.exists) {
        final data = listDoc.data() as Map<String, dynamic>;
        setState(() {
          _isListStarred = (data['suggested_list'] == true);
        });
      }
    } catch (e) {
      print('Error checking list starred status: $e');
    }
  }

  Future<void> _toggleListStarred() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    
    try {
      final ownerId = widget.userId ?? user.uid;
      final newStarredStatus = !_isListStarred;
      
      await FirebaseFirestore.instance
          .collection('users')
          .doc(ownerId)
          .collection('vocabLists')
          .doc(widget.listId)
          .update({
        'suggested_list': newStarredStatus,
      });
      
      setState(() {
        _isListStarred = newStarredStatus;
      });
      
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(newStarredStatus ? 'List starred as suggested!' : 'List unstarred'),
          backgroundColor: AppTheme.mint,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating list: $e'),
          backgroundColor: AppTheme.coral,
        ),
      );
    }
  }

  Query<Map<String, dynamic>> _getFilteredQuery() {
    final ownerId = widget.userId ?? FirebaseAuth.instance.currentUser?.uid;
    print('[DEBUG] Querying words for userId: $ownerId, listId: ${widget.listId}');
    final baseQuery = FirebaseFirestore.instance
        .collection('users')
        .doc(ownerId)
        .collection('vocabLists')
        .doc(widget.listId)
        .collection('words');

    switch (_currentSort) {
      case WordSortOption.newestFirst:
        return baseQuery.orderBy('createdAt', descending: false);
      case WordSortOption.oldestFirst:
        return baseQuery.orderBy('createdAt', descending: true);
      case WordSortOption.alphabeticalAZ:
        return baseQuery.orderBy('target', descending: false);
      case WordSortOption.alphabeticalZA:
        return baseQuery.orderBy('target', descending: true);
      case WordSortOption.easiestFirst:
        return baseQuery.orderBy('hardness', descending: true);
      case WordSortOption.hardestFirst:
        return baseQuery.orderBy('hardness', descending: false);
      case WordSortOption.random:
        return baseQuery;
    }
  }

  void _scrollToBottom([double extraPadding = 50]) {
    // Wait for the next frame to ensure the widget is laid out
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;

      // Calculate the maximum scroll extent
      final maxScroll = _scrollController.position.maxScrollExtent;

      // Scroll to the bottom with some configurable padding
      _scrollController.animateTo(
        maxScroll + extraPadding,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  /// Smoothly scrolls so that the InlineAddWord form (identified by [_addWordKey])
  /// is fully visible. This uses [Scrollable.ensureVisible] which guarantees the
  /// widget is brought into the viewport (more reliable than animating to
  /// `maxScrollExtent`).
  void _scrollToAddWordForm() {
    void tryScroll([int attempts = 0]) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _addWordKey.currentContext;
        print('Scroll attempt $attempts: context is ${ctx != null ? 'available' : 'null'}');
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            alignment: 1.0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
          print('ensureVisible called');
        } else if (attempts < 3) {
          // Try again next frame (widget might not be attached yet)
          tryScroll(attempts + 1);
        } else {
          // Fallback: just scroll to bottom if we can't find the widget
          print('Falling back to scroll to bottom');
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              _scrollController.position.maxScrollExtent + 100,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
        }
      });
    }

    tryScroll();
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

  Future<bool> _updateListTitle() async {
    final newTitle = _titleController.text.trim();
    if (newTitle.isEmpty || newTitle == _listTitle) {
      setState(() => _isEditingTitle = false);
      return false;
    }
    setState(() => _isUpdatingTitle = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Not signed in');
      
      // Get the language of the current list
      final listDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('vocabLists')
          .doc(widget.listId)
          .get();
      final language = listDoc.data()?['language'];
      // Check for duplicate name in the same language, excluding this list
      final existing = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('vocabLists')
          .where('language', isEqualTo: language)
          .where('title', isEqualTo: newTitle)
          .get();
      if (existing.docs.any((doc) => doc.id != widget.listId)) {
        if (!mounted) return false;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A list with this name already exists for this language. Please choose a different name.')),
        );
        setState(() => _isUpdatingTitle = false);
        return false;
      }
      
      // Update only the title field in Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('vocabLists')
          .doc(widget.listId)
          .update({'title': newTitle});
      
      // Update local state without affecting word controllers
      if (!mounted) return false;
      setState(() {
        _listTitle = newTitle;
        _isEditingTitle = false;
      });
      
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('List name updated')),
      );
      return true;
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error updating name: $e')),
      );
      return false;
    } finally {
      if (!mounted) return false;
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update word: $e'),
          backgroundColor: AppTheme.coral,
        ),
      );
    }
  }

  void _addWord(String nativeWord, String foreignWord) async {
    if (nativeWord.isNotEmpty && foreignWord.isNotEmpty) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUserId)
          .collection('vocabLists')
          .doc(widget.listId)
          .collection('words')
          .add({
        ...wordFieldsPayload(target: foreignWord, native: nativeWord),
        'createdAt': FieldValue.serverTimestamp(),
        'hardness': 10,
        ...SrsService.newWordFields(),
        'isVerb': false,
      });
    }
  }

  void _deleteList() async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(_currentUserId)
        .collection('vocabLists')
        .doc(widget.listId)
        .delete();
  }

  void _showAddWordDialog() {
    // Only show the add word dialog if the user is viewing their own list
    if (widget.userId != null && widget.userId != FirebaseAuth.instance.currentUser!.uid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("You can only add words to your own lists.")),
      );
      return;
    }
    showDialog(
      context: context,
      builder: (context) => InlineAddWord(
        listId: widget.listId,
        userId: _currentUserId,
      ),
    );
  }

  void _showDeleteConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete List'),
        content: Text('Are you sure you want to delete the list "$_listTitle"? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              _deleteList();
              Navigator.of(context).popUntil((route) => route.isFirst);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('List "$_listTitle" deleted')),
              );
            },
            style: TextButton.styleFrom(foregroundColor: AppTheme.coral),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showQuizOptionsModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => QuizOptionsModal(
        listId: widget.listId,
        listTitle: widget.listTitle,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isOwnList = widget.userId == null || widget.userId == FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () async {
            if (_isEditingTitle) {
              await _updateListTitle();
              setState(() => _isEditingTitle = false);
            } else if (_isEditingWords) {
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
                // Only update if controllers exist for this word
                if (!_controllers.containsKey(wordId) && !_translationControllers.containsKey(wordId) && !_pastControllers.containsKey(wordId) && !_presentControllers.containsKey(wordId) && !_futureControllers.containsKey(wordId)) {
                  print('Skipping wordId: ' + wordId + ' - no controllers found');
                  continue;
                }
                print('Processing wordId: ' + wordId + ' - controllers exist');
                // Debug prints for target
                print('Comparing controller (target): "' + (_controllers[wordId]?.text ?? 'null') + '" with firestore: "' + wordTarget(wordData) + '"');
                if (norm(_controllers[wordId]?.text) != norm(wordTarget(wordData))) {
                  batch.update(doc.reference, {kTargetField: _controllers[wordId]?.text.trim() ?? ''});
                  changed = true;
                }
                // Debug prints for native
                print('Comparing controller (native): "' + (_translationControllers[wordId]?.text ?? 'null') + '" with firestore: "' + wordNative(wordData) + '"');
                if (norm(_translationControllers[wordId]?.text) != norm(wordNative(wordData))) {
                  batch.update(doc.reference, {kNativeField: _translationControllers[wordId]?.text.trim() ?? ''});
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
                if (changed) {
                  changedCount++;
                  print('Changed detected for wordId: ' + wordId + ', changedCount: ' + changedCount.toString());
                }
              }
              await batch.commit();
              setState(() {
                _isEditingWords = false;
                // Clear all controllers when exiting word edit mode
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
              });
            }
            Navigator.of(context).popUntil((route) => route.isFirst);
          },
        ),
        centerTitle: true,
        title: _isEditingTitle
            ? SizedBox(
                height: 40,
                child: TextField(
                  controller: _titleController,
                  autofocus: true,
                  enabled: !_isUpdatingTitle,
                  onSubmitted: (_) async {
                    await _updateListTitle();
                    setState(() => _isEditingTitle = false);
                  },
                  onEditingComplete: () async {
                    await _updateListTitle();
                    setState(() => _isEditingTitle = false);
                  },
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.ink, fontSize: 20, fontWeight: FontWeight.w600),
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.symmetric(vertical: 0, horizontal: 8),
                    border: InputBorder.none,
                    filled: false,
                  ),
                ),
              )
            : GestureDetector(
                onTap: () {
                  if (isOwnList) {
                    setState(() {
                      _isEditingTitle = true;
                      _isEditingWords = false;
                      _titleController.text = _listTitle;
                    });
                  }
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_privacy == 'public')
                      const Icon(Icons.remove_red_eye, color: AppTheme.inkMuted, size: 22)
                    else if (_privacy == 'friends')
                      const Icon(Icons.people, color: AppTheme.inkMuted, size: 22)
                    else
                      const Icon(Icons.lock, color: AppTheme.inkMuted, size: 22),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _listTitle,
                        style: const TextStyle(color: AppTheme.ink, fontSize: 20, fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
        actions: [
          if (_isEditingTitle || _isEditingWords)
            IconButton(
              icon: const Icon(Icons.check, color: AppTheme.mintDark),
              tooltip: 'Save changes',
              onPressed: () async {
                if (_isEditingTitle) {
                  await _updateListTitle();
                  setState(() => _isEditingTitle = false);
                } else if (_isEditingWords) {
                  print('=== SAVE BUTTON PRESSED - STARTING WORD SAVE ===');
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
                    // Only update if controllers exist for this word
                    if (!_controllers.containsKey(wordId) && !_translationControllers.containsKey(wordId) && !_pastControllers.containsKey(wordId) && !_presentControllers.containsKey(wordId) && !_futureControllers.containsKey(wordId)) {
                      print('Skipping wordId: ' + wordId + ' - no controllers found');
                      continue;
                    }
                    print('Processing wordId: ' + wordId + ' - controllers exist');
                    // Debug prints for target
                    print('Comparing controller (target): "' + (_controllers[wordId]?.text ?? 'null') + '" with firestore: "' + wordTarget(wordData) + '"');
                    if (norm(_controllers[wordId]?.text) != norm(wordTarget(wordData))) {
                      batch.update(doc.reference, {kTargetField: _controllers[wordId]?.text.trim() ?? ''});
                      changed = true;
                    }
                    // Debug prints for native
                    print('Comparing controller (native): "' + (_translationControllers[wordId]?.text ?? 'null') + '" with firestore: "' + wordNative(wordData) + '"');
                    if (norm(_translationControllers[wordId]?.text) != norm(wordNative(wordData))) {
                      batch.update(doc.reference, {kNativeField: _translationControllers[wordId]?.text.trim() ?? ''});
                      changed = true;
                    }
                    if (changed) {
                      changedCount++;
                      print('Changed detected for wordId: ' + wordId + ', changedCount: ' + changedCount.toString());
                    }
                  }
                  await batch.commit();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Saved changes to $changedCount words')),
                  );
                  setState(() => _isEditingWords = false);
                }
              },
            )
          else
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              onSelected: (value) async {
                if (value == 'toggle_star') {
                  _toggleListStarred();
                  return;
                }
                if (value == 'change_privacy') {
                  final newPrivacy = await showDialog<String>(
                    context: context,
                    builder: (context) => SimpleDialog(
                      title: const Text('Change List Privacy'),
                      children: [
                        SimpleDialogOption(
                          onPressed: () => Navigator.pop(context, 'private'),
                          child: Row(
                            children: const [
                              Icon(Icons.lock),
                              SizedBox(width: 8),
                              Text('Private'),
                            ],
                          ),
                        ),
                        SimpleDialogOption(
                          onPressed: () => Navigator.pop(context, 'friends'),
                          child: Row(
                            children: const [
                              Icon(Icons.people),
                              SizedBox(width: 8),
                              Text('Friends Only'),
                            ],
                          ),
                        ),
                        SimpleDialogOption(
                          onPressed: () => Navigator.pop(context, 'public'),
                          child: Row(
                            children: const [
                              Icon(Icons.remove_red_eye),
                              SizedBox(width: 8),
                              Text('Public'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                  if (newPrivacy != null && newPrivacy != _privacy) {
                    final user = FirebaseAuth.instance.currentUser;
                    if (user != null) {
                      await FirebaseFirestore.instance
                          .collection('users')
                          .doc(user.uid)
                          .collection('vocabLists')
                          .doc(widget.listId)
                          .update({'privacy': newPrivacy});
                      setState(() {
                        _privacy = newPrivacy;
                      });
                    }
                  }
                  return;
                }
                if (value == 'edit_title') {
                  setState(() {
                    _isEditingTitle = true;
                    _isEditingWords = false;
                    _titleController.text = _listTitle;
                  });
                } else if (value == 'edit_words') {
                  setState(() {
                    _isEditingWords = true;
                    _isEditingTitle = false;
                  });
                } else if (value == 'reset_hardness') {
                  if (_isEditingWords) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Please finish editing first')),
                    );
                    return;
                  }
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Reset All Difficulties?'),
                      content: const Text('This resets every word in this list to new: hardness back to 10 and its review schedule cleared. Are you sure?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          child: const Text('Reset', style: TextStyle(color: AppTheme.coral)),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    final wordsSnapshot = await FirebaseFirestore.instance
                        .collection('users')
                        .doc(FirebaseAuth.instance.currentUser?.uid)
                        .collection('vocabLists')
                        .doc(widget.listId)
                        .collection('words')
                        .get();
                    final batch = FirebaseFirestore.instance.batch();
                    for (var doc in wordsSnapshot.docs) {
                      batch.update(doc.reference, {
                        'hardness': 10,
                        ...SrsService.newWordFields(),
                      });
                    }
                    await batch.commit();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('All word difficulties reset to neutral (10)')),
                    );
                  }
                } else if (value == 'upload_csv') {
                  if (_isEditingWords) {
                    if (!mounted) return;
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
                } else if (value == 'delete') {
                  _showDeleteConfirmation();
                }
              },
              itemBuilder: (context) => [
                if (_isAdmin)
                  PopupMenuItem(
                    value: 'toggle_star',
                    child: Text(_isListStarred ? 'Unstar List' : 'Star List'),
                  ),
                if (isOwnList)
                  const PopupMenuItem(
                    value: 'change_privacy',
                    child: Text('Change Privacy'),
                  ),
                if (isOwnList)
                  const PopupMenuItem(
                    value: 'edit_title',
                    child: Text('Edit Title'),
                  ),
                if (isOwnList)
                  const PopupMenuItem(
                    value: 'edit_words',
                    child: Text('Edit Words'),
                  ),
                if (isOwnList)
                  const PopupMenuItem(
                    value: 'reset_hardness',
                    child: Text('Reset All Word Difficulties'),
                  ),
                if (isOwnList)
                  const PopupMenuItem(
                    value: 'upload_csv',
                    child: Text('Import CSV'),
                  ),
                if (isOwnList)
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Delete List'),
                  ),
              ],
            ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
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
              Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    bottom: BorderSide(color: AppTheme.hairline),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: AppTheme.indigoLight,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.indigoMid,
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
                    if (widget.userId == null || widget.userId == FirebaseAuth.instance.currentUser!.uid) ...[
                    FilledButton.icon(
                      onPressed: () {
                        if (_isEditingWords) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please finish editing first')),
                          );
                          return;
                        }
                        setState(() {
                          _isAddingWord = true;
                          _addMultiple = false;
                        });
                        
                        // Only scroll if there are existing words in the list
                        if (words.isNotEmpty) {
                          Future.delayed(const Duration(milliseconds: 200), () {
                            if (mounted && _scrollController.hasClients) {
                              // Recalculate after the form has been built
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                final currentScroll = _scrollController.offset;
                                final maxScroll = _scrollController.position.maxScrollExtent;
                                final targetScroll = maxScroll + 300;
                                print('Add Word scroll debug:');
                                print('  Current scroll: $currentScroll');
                                print('  Max scroll extent: $maxScroll');
                                print('  Target scroll: $targetScroll');
                                print('  Scroll distance: ${targetScroll - currentScroll}');
                                _scrollController.animateTo(
                                  targetScroll,
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeOut,
                                );
                              });
                            }
                          });
                        }
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add Word'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.indigo,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                    ),
                    ],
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
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        itemCount: words.length + (_isAddingWord ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (_isAddingWord && index == words.length) {
                            return Column(
                              key: _addWordKey,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                InlineAddWord(
                                  listId: widget.listId,
                                  userId: _currentUserId,
                                  listLanguage: _listLanguage,
                                  onComplete: () => setState(() => _isAddingWord = false),
                                  addMultiple: _addMultiple,
                                  onAddMultipleChanged: (value) => setState(() => _addMultiple = value),
                                  onWordAdded: () {
                                    if (_addMultiple) {
                                       print('=== ADD MULTIPLE DEBUG ===');
                                       print('Current scroll position: ${_scrollController.offset}');
                                       print('Max scroll extent: ${_scrollController.position.maxScrollExtent}');
                                       print('Target scroll: ${_scrollController.position.maxScrollExtent + 50}');
                                       
                                       // Only scroll if there are more than 2 words in the list
                                       // This prevents unnecessary scrolling when there are only 1-2 words
                                       if (words.length > 2) {
                                         // 100ms delay then scroll to bottom
                                         Future.delayed(const Duration(milliseconds: 100), () {
                                           if (mounted) {
                                             print('After 100ms delay:');
                                             print('  Current scroll position: ${_scrollController.offset}');
                                             print('  Max scroll extent: ${_scrollController.position.maxScrollExtent}');
                                             print('  New target scroll: ${_scrollController.position.maxScrollExtent + 50}');
                                             
                                             _scrollController.animateTo(
                                               _scrollController.position.maxScrollExtent + 50,
                                               duration: const Duration(milliseconds: 200),
                                               curve: Curves.easeOut,
                                             ).then((_) {
                                               print('Scroll animation completed');
                                               print('  Final scroll position: ${_scrollController.offset}');
                                               
                                               // Refocus the word field after scroll completes
                                               Future.delayed(const Duration(milliseconds: 150), () {
                                                 if (mounted) {
                                                   print('Refocusing word field after scroll');
                                                   // Trigger a rebuild to refocus the word field
                                                   setState(() {});
                                                 }
                                               });
                                             });
                                           }
                                         });
                                       } else {
                                         print('Skipping scroll - only ${words.length} words in list');
                                       }
                                     }
                                   },
                                ),
                              ],
                            );
                          }
                          final wordDoc = words[index];
                          final wordData = wordDoc.data();
                          final wordId = wordDoc.id;

                          // Initialize controllers if in edit mode
                          if (_isEditingWords) {
                            _controllers[wordId] ??= TextEditingController(text: wordTarget(wordData));
                            _translationControllers[wordId] ??= TextEditingController(text: wordNative(wordData));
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
                              color: AppTheme.coral,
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
                                      "Are you sure you want to delete '${wordTarget(wordData)}'?",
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
                                          style: TextStyle(color: AppTheme.coral),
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
                                    content: Text("'${wordTarget(wordData)}' deleted"),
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
                                    backgroundColor: AppTheme.coral,
                                  ),
                                );
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 10.0),
                              child: _isEditingWords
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
                                    userId: _currentUserId,
                                    languageCode: _listLanguageCode,
                                    language: _listLanguage,
                                  ),
                            ),
                          );
                        },
                      ),
              ),
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(color: AppTheme.hairline),
                  ),
                  boxShadow: AppTheme.shadowLifted,
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                      if (widget.userId != null && widget.userId != FirebaseAuth.instance.currentUser!.uid) ...[
                        FilledButton.icon(
                          onPressed: () async {
                            // Show modal to enter new list name
                            showDialog(
                              context: context,
                              builder: (context) => CopyListModal(
                                sourceListId: widget.listId,
                                sourceUserId: widget.userId!,
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy),
                          label: const Text(
                            'Copy List',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.indigo,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            minimumSize: const Size(double.infinity, 0),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ] else ...[
                      FilledButton.icon(
                        onPressed: () {
                          if (_isEditingWords) {
                            if (!mounted) return;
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
                                  userId: widget.userId,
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
                          backgroundColor: AppTheme.indigo,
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
                          if (_isEditingWords) {
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Please finish editing first')),
                            );
                            return;
                          }
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            builder: (context) => QuizOptionsModal(
                              listId: widget.listId,
                              listTitle: widget.listTitle,
                                userId: widget.userId,
                            ),
                          );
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
                          backgroundColor: AppTheme.mint,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          minimumSize: const Size(double.infinity, 0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      ],
                        ],
                      ),
                    ),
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