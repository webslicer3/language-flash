import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

class InlineAddWord extends StatefulWidget {
  final String listId;
  final VoidCallback? onComplete;
  final bool addMultiple;
  final VoidCallback? onWordAdded;
  final String? userId;

  const InlineAddWord({
    super.key,
    required this.listId,
    this.onComplete,
    this.addMultiple = false,
    this.onWordAdded,
    this.userId,
  });

  @override
  State<InlineAddWord> createState() => _InlineAddWordState();
}

class _InlineAddWordState extends State<InlineAddWord> with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();
  final _wordController = TextEditingController();
  final _translationController = TextEditingController();
  final _pastController = TextEditingController();
  final _presentController = TextEditingController();
  final _futureController = TextEditingController();
  final FocusNode _wordFocusNode = FocusNode();
  bool _isLoading = false;
  bool _showVerbOption = false;
  bool _isVerb = false;

  // Method to refocus the word field
  void refocusWordField() {
    print('Refocusing word field via method call');
    _wordFocusNode.requestFocus();
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadUserSettings();
    // Automatically focus the word field when the form is shown
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _wordFocusNode.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(InlineAddWord oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Refocus the word field when widget updates (for multiple add mode)
    if (widget.addMultiple) {
      print('Widget updated in multiple mode - checking if should refocus');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _wordController.text.isEmpty) {
          print('Refocusing word field after widget update');
          _wordFocusNode.requestFocus();
        }
      });
    }
  }

  Future<void> _loadUserSettings() async {
    try {
      final userId = widget.userId ?? FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();

      if (userDoc.exists) {
        final data = userDoc.data() as Map<String, dynamic>;
        if (mounted) {
          setState(() {
            _showVerbOption = data['showVerbOption'] ?? false;
            print('Verb option setting loaded in inline add: $_showVerbOption'); // Debug print
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading settings: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _wordController.dispose();
    _translationController.dispose();
    _pastController.dispose();
    _presentController.dispose();
    _futureController.dispose();
    _wordFocusNode.dispose();
    super.dispose();
  }

  void _resetForm() {
    print('=== FORM RESET DEBUG ===');
    print('Form being reset - clearing all controllers');
    _wordController.clear();
    _translationController.clear();
    _pastController.clear();
    _presentController.clear();
    _futureController.clear();
    _isVerb = false;
    
    // Remove focus to prevent layout issues during scroll
    _wordFocusNode.unfocus();
    print('Focus removed from word field');
    
    print('Form reset complete');
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final userId = widget.userId ?? FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) {
        throw Exception("User not logged in.");
      }

      final wordData = {
        'word': _wordController.text.trim(),
        'translation': _translationController.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'hardness': 10,
      };

      // Add verb-related fields if verb option is enabled and word is marked as verb
      if (_showVerbOption && _isVerb) {
        wordData.addAll({
          'isVerb': true,
          'past': _pastController.text.trim(),
          'present': _presentController.text.trim(),
          'future': _futureController.text.trim(),
        });
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('vocabLists')
          .doc(widget.listId)
          .collection('words')
          .add(wordData);
      
      if (widget.addMultiple) {
        _resetForm();
        // Call onWordAdded after the form has reset
        widget.onWordAdded?.call();
      } else {
        widget.onComplete?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding word: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Colors.grey.shade200,
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 1,
                    child: TextFormField(
                      controller: _wordController,
                      focusNode: _wordFocusNode,
                      decoration: InputDecoration(
                        hintText: 'Word',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Color(0xFFD1D5DB), width: 2),
                        ),
                        filled: true,
                        fillColor: const Color(0xFFFAFAFA),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(30),
                      ],
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter a word';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 1,
                    child: TextFormField(
                      controller: _translationController,
                      decoration: InputDecoration(
                        hintText: 'Translation',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Color(0xFFD1D5DB), width: 2),
                        ),
                        filled: true,
                        fillColor: const Color(0xFFFAFAFA),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      textAlign: TextAlign.end,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(30),
                      ],
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter a translation';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              if (_showVerbOption) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text('Is this a verb?'),
                    const SizedBox(width: 8),
                    Switch(
                      value: _isVerb,
                      onChanged: (value) => setState(() => _isVerb = value),
                      activeColor: Colors.blue,
                    ),
                  ],
                ),
                if (_isVerb) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _pastController,
                          decoration: const InputDecoration(
                            labelText: 'Past Tense',
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            isDense: true,
                          ),
                          validator: _isVerb
                              ? (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Required';
                                  }
                                  return null;
                                }
                              : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _presentController,
                          decoration: const InputDecoration(
                            labelText: 'Present Tense',
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            isDense: true,
                          ),
                          validator: _isVerb
                              ? (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Required';
                                  }
                                  return null;
                                }
                              : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _futureController,
                          decoration: const InputDecoration(
                            labelText: 'Future Tense',
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            isDense: true,
                          ),
                          validator: _isVerb
                              ? (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Required';
                                  }
                                  return null;
                                }
                              : null,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => widget.onComplete?.call(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _submitForm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
} 