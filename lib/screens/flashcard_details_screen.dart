import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FlashcardDetailsScreen extends StatefulWidget {
  final String listId;
  final String listTitle;

  const FlashcardDetailsScreen({
    super.key,
    required this.listId,
    required this.listTitle,
  });

  @override
  State<FlashcardDetailsScreen> createState() => _FlashcardDetailsScreenState();
}

class _FlashcardDetailsScreenState extends State<FlashcardDetailsScreen> with SingleTickerProviderStateMixin {
  bool _isShowingFront = true;
  List<QueryDocumentSnapshot> _words = [];
  int _currentIndex = 0;
  int _correctCount = 0;
  int _reviewedCount = 0;
  bool _isLoading = true;

  // For the 'Tap to flip' hint
  bool _showFlipHint = true;
  late AnimationController _hintFadeController;
  late Animation<double> _hintFadeAnimation;

  @override
  void initState() {
    super.initState();
    _loadWords();
    _hintFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _hintFadeAnimation = CurvedAnimation(
      parent: _hintFadeController,
      curve: Curves.easeOut,
    );
    // Hide the hint after 5 seconds if not tapped
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted && _showFlipHint) {
        _hintFadeController.forward();
        setState(() => _showFlipHint = false);
      }
    });
  }

  @override
  void dispose() {
    _hintFadeController.dispose();
    super.dispose();
  }

  Future<void> _loadWords() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(FirebaseAuth.instance.currentUser?.uid)
          .collection('vocabLists')
          .doc(widget.listId)
          .collection('words')
          .get();

      setState(() {
        _words = snapshot.docs;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading words: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Map<String, dynamic>? get currentWord {
    if (_words.isEmpty || _currentIndex >= _words.length) return null;
    return _words[_currentIndex].data() as Map<String, dynamic>;
  }

  void _handleDifficultySelection(String difficulty) {
    // TODO: Implement spaced repetition logic
    setState(() {
      _reviewedCount++;
      if (difficulty != 'Hard') {
        _correctCount++;
      }
      if (_currentIndex < _words.length - 1) {
        _currentIndex++;
        _isShowingFront = true;
      } else {
        // TODO: Handle end of review
        Navigator.pop(context);
      }
    });
  }

  void _handleCardTap() {
    setState(() => _isShowingFront = !_isShowingFront);
    if (_showFlipHint) {
      _hintFadeController.forward();
      setState(() => _showFlipHint = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.listTitle),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, color: Colors.white),
            label: const Text(
              'End Review',
              style: TextStyle(color: Colors.white),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _words.isEmpty
              ? Center(
                  child: Text(
                    'No words to review',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey.shade600,
                    ),
                  ),
                )
              : Column(
                  children: [
                    LinearProgressIndicator(
                      value: _words.isEmpty ? 0 : _currentIndex / _words.length,
                      backgroundColor: Colors.blue.shade100,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.blue.shade700),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        border: Border(
                          bottom: BorderSide(
                            color: Colors.grey.shade300,
                            width: 1,
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildStatItem('Remaining', '${_words.length - _currentIndex}'),
                          _buildStatItem('Reviewed', '$_reviewedCount'),
                          _buildStatItem('Correct', '$_correctCount'),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            GestureDetector(
                              onTap: _handleCardTap,
                              child: Center(
                                child: AspectRatio(
                                  aspectRatio: 3 / 2,
                                  child: Card(
                                    elevation: 4,
                                    clipBehavior: Clip.antiAlias,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: AnimatedSwitcher(
                                      duration: const Duration(milliseconds: 300),
                                      transitionBuilder: (Widget child, Animation<double> animation) {
                                        return AnimatedBuilder(
                                          animation: animation,
                                          builder: (context, child) {
                                            final angle = animation.value * 3.14159;
                                            return Transform(
                                              transform: Matrix4.identity()
                                                ..setEntry(3, 2, 0.001)
                                                ..rotateY(angle),
                                              alignment: Alignment.center,
                                              child: angle >= 1.57079 ? Transform(
                                                transform: Matrix4.identity()..rotateY(3.14159),
                                                alignment: Alignment.center,
                                                child: child,
                                              ) : child,
                                            );
                                          },
                                          child: child,
                                        );
                                      },
                                      child: Container(
                                        key: ValueKey<bool>(_isShowingFront),
                                        width: double.infinity,
                                        height: double.infinity,
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          border: Border.all(
                                            color: Colors.grey.shade300,
                                            width: 1,
                                          ),
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        padding: const EdgeInsets.all(24),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            if (_isShowingFront) ...[
                                              if (currentWord?['isVerb'] ?? false) ...[
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                                  children: [
                                                    _buildTenseColumn('Past', currentWord?['past']),
                                                    _buildTenseColumn('Present', currentWord?['present']),
                                                    _buildTenseColumn('Future', currentWord?['future']),
                                                  ],
                                                ),
                                              ] else ...[
                                                Text(
                                                  currentWord?['word'] ?? '',
                                                  style: const TextStyle(
                                                    fontSize: 32,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                  textAlign: TextAlign.center,
                                                ),
                                              ],
                                              const SizedBox(height: 8),
                                              if (currentWord?['isVerb'] ?? false)
                                                Text(
                                                  '(verb)',
                                                  style: TextStyle(
                                                    fontSize: 16,
                                                    color: Colors.blue.shade700,
                                                  ),
                                                ),
                                            ] else ...[
                                              Text(
                                                currentWord?['translation'] ?? '',
                                                style: const TextStyle(
                                                  fontSize: 32,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                              if (currentWord?['isVerb'] ?? false) ...[
                                                const SizedBox(height: 16),
                                                Text(
                                                  currentWord?['word'] ?? '',
                                                  style: const TextStyle(
                                                    fontSize: 24,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                  textAlign: TextAlign.center,
                                                ),
                                              ],
                                            ],
                                            const SizedBox(height: 24),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 22,
                              child: AnimatedOpacity(
                                opacity: _showFlipHint ? 1.0 : 0.0,
                                duration: const Duration(milliseconds: 500),
                                child: Center(
                                  child: Text(
                                    'Tap to flip',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildDifficultyButton('Hard', Colors.red.shade100, Colors.red),
                          _buildDifficultyButton('Good', Colors.blue.shade100, Colors.blue),
                          _buildDifficultyButton('Easy', Colors.green.shade100, Colors.green),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Widget _buildTenseColumn(String label, String? value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value ?? '-',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildDifficultyButton(String label, Color bgColor, Color textColor) {
    return ElevatedButton(
      onPressed: () => _handleDifficultySelection(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: bgColor,
        foregroundColor: textColor,
        padding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 12,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
} 