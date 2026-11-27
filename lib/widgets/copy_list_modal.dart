import 'package:flutter/material.dart';
import '../services/srs_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../screens/list_details_screen.dart';
import '../theme/app_theme.dart';

class CopyListModal extends StatefulWidget {
  final String sourceListId;
  final String sourceUserId;

  const CopyListModal({
    super.key,
    required this.sourceListId,
    required this.sourceUserId,
  });

  @override
  State<CopyListModal> createState() => _CopyListModalState();
}

class _CopyListModalState extends State<CopyListModal> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  bool _isLoading = false;
  String? _error;
  String? _originalTitle;

  @override
  void initState() {
    super.initState();
    _fetchOriginalTitle();
  }

  Future<void> _fetchOriginalTitle() async {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.sourceUserId)
        .collection('vocabLists')
        .doc(widget.sourceListId)
        .get();
    if (doc.exists) {
      final data = doc.data();
      if (data != null && data['title'] != null) {
        setState(() {
          _originalTitle = data['title'];
          _nameController.text = data['title'];
        });
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _copyList() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      setState(() {
        _isLoading = false;
        _error = 'Not signed in.';
      });
      return;
    }
    final newName = _nameController.text.trim();
    if (newName.isEmpty) {
      setState(() {
        _isLoading = false;
        _error = 'Please enter a name.';
      });
      return;
    }
    try {
      // Get source list metadata
      final sourceListDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.sourceUserId)
          .collection('vocabLists')
          .doc(widget.sourceListId)
          .get();
      if (!sourceListDoc.exists) {
        setState(() {
          _isLoading = false;
          _error = 'Source list not found.';
        });
        return;
      }
      final sourceData = sourceListDoc.data()!;
      final language = sourceData['language'] ?? '';
      // Get user's default privacy
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get();
      final userData = userDoc.data() ?? {};
      final defaultPrivacy = (userData['defaultPrivacy'] ?? 'private').toString().toLowerCase();
      // Check for duplicate name in the same language
      final existing = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .collection('vocabLists')
          .where('language', isEqualTo: language)
          .where('title', isEqualTo: newName)
          .get();
      if (existing.docs.isNotEmpty) {
        setState(() {
          _isLoading = false;
          _error = 'You already have a list with this name for this language.';
        });
        return;
      }
      // Prepare new list data
      final newListData = Map<String, dynamic>.from(sourceData)
        ..remove('createdAt')
        ..remove('lastAccessed')
        ..remove('totalReviews')
        ..remove('wordCount')
        ..remove('hardWords')
        ..remove('easyWords')
        ..remove('masteredWords')
        ..remove('privacy')
        ..['title'] = newName
        ..['createdAt'] = FieldValue.serverTimestamp()
        ..['privacy'] = defaultPrivacy;
      // Create new list
      final newListRef = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .collection('vocabLists')
          .add(newListData);
      // Copy words
      final wordsSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.sourceUserId)
          .collection('vocabLists')
          .doc(widget.sourceListId)
          .collection('words')
          .get();
      final batch = FirebaseFirestore.instance.batch();
      for (final wordDoc in wordsSnapshot.docs) {
        final wordData = Map<String, dynamic>.from(wordDoc.data())
          ..['hardness'] = 10
          ..remove('mastered')
          ..remove('lastReviewed')
          // The copy starts with a fresh review schedule.
          ..addAll(SrsService.newWordFields());
        batch.set(
          newListRef.collection('words').doc(),
          wordData,
        );
      }
      await batch.commit();
      if (mounted) {
        Navigator.of(context).pop();
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => ListDetailsScreen(
              listId: newListRef.id,
              listTitle: newName,
            ),
          ),
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('List copied successfully!')),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = 'Error copying list: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Copy List'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Enter a name for your new list:'),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'List Name',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a name.';
                }
                return null;
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppTheme.coral)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isLoading
              ? null
              : () {
                  if (_formKey.currentState!.validate()) {
                    _copyList();
                  }
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.indigo,
            foregroundColor: Colors.white,
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Copy'),
        ),
      ],
    );
  }
} 