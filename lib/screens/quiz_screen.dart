import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/enums.dart';
import '../widgets/quiz_options_modal.dart';
import 'quiz_debrief_screen.dart';

class QuizScreen extends StatefulWidget {
  final String listId;
  final String listTitle;
  final WordSortOption orderMode;
  final QuizDisplayMode displayMode;
  final QuizMode quizMode;

  const QuizScreen({
    super.key,
    required this.listId,
    required this.listTitle,
    required this.orderMode,
    required this.displayMode,
    required this.quizMode,
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  final _answerController = TextEditingController();
  final FocusNode _answerFocusNode = FocusNode();
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _words = [];
  int _currentIndex = 0;
  int _correctCount = 0;
  int _totalQuestions = 0;
  bool _isLoading = true;
  bool _showingFeedback = false;
  bool _isCorrect = false;
  String _currentAnswer = '';
  String _currentQuestion = '';
  bool _isQuestionWord = true;

  @override
  void initState() {
    super.initState();
    _loadWords();
  }

  @override
  void dispose() {
    _answerController.dispose();
    _answerFocusNode.dispose();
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

      _words = snapshot.docs;
      _totalQuestions = _words.length;

      // Apply sorting based on order mode
      switch (widget.orderMode) {
        case WordSortOption.newestFirst:
          _words.sort((a, b) => (b.data()['createdAt'] ?? Timestamp.now())
              .compareTo(a.data()['createdAt'] ?? Timestamp.now()));
          break;
        case WordSortOption.oldestFirst:
          _words.sort((a, b) => (a.data()['createdAt'] ?? Timestamp.now())
              .compareTo(b.data()['createdAt'] ?? Timestamp.now()));
          break;
        case WordSortOption.alphabeticalAZ:
          _words.sort((a, b) =>
              (a.data()['word'] ?? '').compareTo(b.data()['word'] ?? ''));
          break;
        case WordSortOption.alphabeticalZA:
          _words.sort((a, b) =>
              (b.data()['word'] ?? '').compareTo(a.data()['word'] ?? ''));
          break;
        case WordSortOption.easiestFirst:
          _words.sort((a, b) =>
              (a.data()['ease'] ?? 0).compareTo(b.data()['ease'] ?? 0));
          break;
        case WordSortOption.hardestFirst:
          _words.sort((a, b) =>
              (b.data()['ease'] ?? 0).compareTo(a.data()['ease'] ?? 0));
          break;
        case WordSortOption.random:
          _words.shuffle();
          break;
      }

      if (_words.isNotEmpty) {
        _setCurrentQuestion();
      }

      setState(() => _isLoading = false);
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

  void _setCurrentQuestion() {
    if (_words.isEmpty) return;

    final currentWord = _words[_currentIndex].data();
    _isQuestionWord = widget.displayMode == QuizDisplayMode.wordFirst ||
        (widget.displayMode == QuizDisplayMode.mixed && _currentIndex % 2 == 0);

    _currentQuestion = _isQuestionWord
        ? currentWord['word'] ?? ''
        : currentWord['translation'] ?? '';
    _currentAnswer = _isQuestionWord
        ? currentWord['translation'] ?? ''
        : currentWord['word'] ?? '';

    _answerController.clear();
    _answerFocusNode.requestFocus();
  }

  void _checkAnswer() async {
    final userAnswer = _answerController.text.trim().toLowerCase();
    final correctAnswer = _currentAnswer.toLowerCase();
    final isCorrect = userAnswer == correctAnswer;

    // Update hardness score based on answer
    final currentWord = _words[_currentIndex];
    final currentHardness = (currentWord.data()['hardness'] ?? 10).toDouble();
    double newHardness;
    
    if (isCorrect) {
      // If correct, decrease hardness (like 'Easy' in flashcard mode)
      newHardness = (currentHardness - 1.0).clamp(0, 20);
    } else {
      // If incorrect, increase hardness (like 'Hard' in flashcard mode)
      newHardness = (currentHardness + 1.5).clamp(0, 20);
    }

    // Update the hardness in Firestore
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(FirebaseAuth.instance.currentUser?.uid)
          .collection('vocabLists')
          .doc(widget.listId)
          .collection('words')
          .doc(currentWord.id)
          .update({'hardness': newHardness});
      // --- Add/update activityDates for streak tracking ---
      final now = DateTime.now();
      final today = "${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId != null) {
        final userDoc = FirebaseFirestore.instance.collection('users').doc(userId);
        await userDoc.set({
          'activityDates': FieldValue.arrayUnion([today]),
          'dailyPracticeCounts.$today': FieldValue.increment(1),
        }, SetOptions(merge: true));
        // Update lastAccessed for this list
        await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('vocabLists')
          .doc(widget.listId)
          .update({'lastAccessed': FieldValue.serverTimestamp()});
      }
      // --- End streak tracking update ---
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating word difficulty: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }

    setState(() {
      _showingFeedback = true;
      _isCorrect = isCorrect;
      if (isCorrect) _correctCount++;
    });

    // Move to next question after a delay
    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;

      setState(() {
        _showingFeedback = false;
        _currentIndex++;

        if (_currentIndex >= _words.length) {
          if (widget.quizMode == QuizMode.infinite) {
            _currentIndex = 0;
            _words.shuffle();
          } else {
            // Show debrief screen
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => QuizDebriefScreen(
                  listId: widget.listId,
                  listTitle: widget.listTitle,
                  totalQuestions: _currentIndex,
                  correctCount: _correctCount,
                ),
              ),
            );
            return;
          }
        }

        _setCurrentQuestion();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.listTitle),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () async {
            // Show confirmation dialog
            final shouldExit = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Exit Quiz?'),
                content: const Text('Are you sure you want to quit? Your progress will be lost.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Exit'),
                  ),
                ],
              ),
            );
            if (shouldExit == true && mounted) {
              // Show debrief screen before exiting
              Navigator.pushReplacement(
                context,
                PageRouteBuilder(
                  pageBuilder: (context, animation, secondaryAnimation) => QuizDebriefScreen(
                    listId: widget.listId,
                    listTitle: widget.listTitle,
                    totalQuestions: _currentIndex,
                    correctCount: _correctCount,
                  ),
                  transitionsBuilder: (context, animation, secondaryAnimation, child) {
                    const begin = Offset(0.0, 1.0);
                    const end = Offset.zero;
                    const curve = Curves.easeInOut;
                    var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
                    var offsetAnimation = animation.drive(tween);
                    return SlideTransition(position: offsetAnimation, child: child);
                  },
                  fullscreenDialog: true,
                ),
              );
            }
          },
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _words.isEmpty
              ? Center(
                  child: Text(
                    'No words to quiz',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey.shade600,
                    ),
                  ),
                )
              : Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Progress indicator
                          LinearProgressIndicator(
                            value: widget.quizMode == QuizMode.infinite
                                ? null
                                : (_currentIndex + 1) / _totalQuestions,
                            backgroundColor: Colors.grey.shade200,
                            valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.blue.shade400),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.quizMode == QuizMode.infinite
                                ? 'Question ${_currentIndex + 1}'
                                : 'Question ${_currentIndex + 1} of $_totalQuestions',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 32),
                          // Question
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.grey.shade200,
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.grey.shade200,
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                Text(
                                  _isQuestionWord ? 'Word' : 'Translation',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _currentQuestion,
                                  style: const TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          // Answer input
                          TextField(
                            controller: _answerController,
                            focusNode: _answerFocusNode,
                            decoration: InputDecoration(
                              hintText: _isQuestionWord
                                  ? 'Enter translation'
                                  : 'Enter word',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 16,
                              ),
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 18),
                            onSubmitted: (_) => _checkAnswer(),
                          ),
                          if (_showingFeedback) ...[
                            const SizedBox(height: 24),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: _isCorrect
                                    ? Colors.green.shade50
                                    : Colors.red.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _isCorrect
                                      ? Colors.green.shade200
                                      : Colors.red.shade200,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    _isCorrect
                                        ? Icons.check_circle
                                        : Icons.error,
                                    color: _isCorrect
                                        ? Colors.green
                                        : Colors.red,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      _isCorrect
                                          ? 'Correct!'
                                          : 'Correct answer: $_currentAnswer',
                                      style: TextStyle(
                                        color: _isCorrect
                                            ? Colors.green.shade700
                                            : Colors.red.shade700,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Submit button
                    Positioned(
                      right: 24,
                      bottom: 24,
                      child: FloatingActionButton(
                        onPressed: _checkAnswer,
                        backgroundColor: Colors.blue,
                        child: const Icon(
                          Icons.check,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
} 