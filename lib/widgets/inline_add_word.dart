import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

class InlineAddWord extends StatefulWidget {
  final String listId;
  final VoidCallback onComplete;
  final bool addMultiple;
  final VoidCallback onWordAdded;

  const InlineAddWord({
    super.key,
    required this.listId,
    required this.onComplete,
    required this.addMultiple,
    required this.onWordAdded,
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
  bool _isVerb = false;
  bool _isLoading = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _wordController.dispose();
    _translationController.dispose();
    _pastController.dispose();
    _presentController.dispose();
    _futureController.dispose();
    super.dispose();
  }

  void _resetForm() {
    _wordController.clear();
    _translationController.clear();
    _pastController.clear();
    _presentController.clear();
    _futureController.clear();
    setState(() {
      _isVerb = false;
    });
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final wordData = {
        'word': _wordController.text.trim(),
        'translation': _translationController.text.trim(),
        'isVerb': _isVerb,
        'createdAt': FieldValue.serverTimestamp(),
        'ease': 2.5,
        'hardness': 10,
      };

      if (_isVerb) {
        wordData.addAll({
          'past': _pastController.text.trim().isEmpty ? '-' : _pastController.text.trim(),
          'present': _presentController.text.trim().isEmpty ? '-' : _presentController.text.trim(),
          'future': _futureController.text.trim().isEmpty ? '-' : _futureController.text.trim(),
        });
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(FirebaseAuth.instance.currentUser?.uid)
          .collection('vocabLists')
          .doc(widget.listId)
          .collection('words')
          .add(wordData);

      widget.onWordAdded();
      
      if (widget.addMultiple) {
        _resetForm();
      } else {
      widget.onComplete();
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
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 1,
                    child: TextFormField(
                      controller: _wordController,
                      decoration: const InputDecoration(
                        hintText: 'Word',
                        border: InputBorder.none,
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
                  Expanded(
                    flex: 1,
                    child: TextFormField(
                      controller: _translationController,
                      decoration: const InputDecoration(
                        hintText: 'Translation',
                        border: InputBorder.none,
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
              const SizedBox(height: 8),
              Row(
                children: [
                  Checkbox(
                    value: _isVerb,
                    onChanged: (value) {
                      setState(() => _isVerb = value ?? false);
                    },
                  ),
                  const Text('Is a verb'),
                  const Spacer(),
                  TextButton(
                    onPressed: () => widget.onComplete(),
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
              if (_isVerb) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _pastController,
                        decoration: const InputDecoration(
                          hintText: 'Past',
                          border: InputBorder.none,
                        ),
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(30),
                        ],
                        validator: (value) {
                          if (_isVerb && (value == null || value.trim().isEmpty)) {
                            return 'Please enter at least one tense';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextFormField(
                        controller: _presentController,
                        decoration: const InputDecoration(
                          hintText: 'Present',
                          border: InputBorder.none,
                        ),
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(30),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextFormField(
                        controller: _futureController,
                        decoration: const InputDecoration(
                          hintText: 'Future',
                          border: InputBorder.none,
                        ),
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(30),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
} 