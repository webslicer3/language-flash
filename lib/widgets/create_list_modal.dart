import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/languages.dart';
import '../theme/app_theme.dart';

class CreateListModal extends StatefulWidget {
  const CreateListModal({super.key});

  @override
  State<CreateListModal> createState() => _CreateListModalState();
}

class _CreateListModalState extends State<CreateListModal> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  String? _selectedLanguage;
  String? _errorMessage;
  String _privacy = 'private';

  @override
  void initState() {
    super.initState();
    _loadDefaultPrivacy();
  }

  Future<void> _loadDefaultPrivacy() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    if (doc.exists) {
      setState(() {
        _privacy = (doc.data()?['defaultPrivacy'] ?? 'private').toString().toLowerCase();
        if (_privacy == 'friends') _privacy = 'friends';
        if (_privacy == 'public') _privacy = 'public';
        if (_privacy == 'private') _privacy = 'private';
      });
    }
  }

  Future<void> _createList() async {
    if (!_formKey.currentState!.validate() || _selectedLanguage == null) {
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      // Check for duplicate list name in the same language
      final trimmedTitle = _titleController.text.trim();
      final existing = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('vocabLists')
          .where('language', isEqualTo: _selectedLanguage)
          .where('title', isEqualTo: trimmedTitle)
          .get();
      if (existing.docs.isNotEmpty) {
        setState(() {
          _errorMessage = 'A list with this name already exists for this language. Please choose a different name.';
        });
        return;
      }
      setState(() {
        _errorMessage = null;
      });

      // Get the highest position value for the selected language
      final positionSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('vocabLists')
          .where('language', isEqualTo: _selectedLanguage)
          .orderBy('position', descending: true)
          .limit(1)
          .get();

      int position = 0;
      if (positionSnapshot.docs.isNotEmpty) {
        position = (positionSnapshot.docs.first.data()['position'] as int?) ?? 0;
        position += 1;
      }

      final listRef = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('vocabLists')
          .add({
        'title': _titleController.text.trim(),
        'language': _selectedLanguage,
        'languageCode': supportedLanguages[_selectedLanguage],
        'createdAt': FieldValue.serverTimestamp(),
        'position': position,
        'privacy': _privacy,
      });

      if (mounted) {
        Navigator.pop(context, listRef);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error creating list: $e')),
      );
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Create New Vocab List',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'List Name',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a list name';
                }
                return null;
              },
            ),
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: AppTheme.coral, fontSize: 14),
                ),
              ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedLanguage,
              decoration: const InputDecoration(
                labelText: 'Select Language',
                border: OutlineInputBorder(),
              ),
              items: supportedLanguages.keys.map((String language) {
                return DropdownMenuItem<String>(
                  value: language,
                  child: Text(language),
                );
              }).toList(),
              onChanged: (String? newValue) {
                setState(() {
                  _selectedLanguage = newValue;
                });
              },
              validator: (value) {
                if (value == null) {
                  return 'Please select a language';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _createList,
                  child: const Text('Save'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.indigo,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
} 