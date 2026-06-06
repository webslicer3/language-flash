import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:languageflash/screens/debrief_screen.dart';
import 'package:languageflash/utils/word_fields.dart';

class FlashcardDetailsScreen extends StatefulWidget {
  final String listId;
  final String listTitle;
  final String? userId;

  const FlashcardDetailsScreen({
    super.key,
    required this.listId,
    required this.listTitle,
    this.userId,
  });

  @override
  State<FlashcardDetailsScreen> createState() => _FlashcardDetailsScreenState();
}

class _FlashcardDetailsScreenState extends State<FlashcardDetailsScreen> with SingleTickerProviderStateMixin {
  bool _isShowingFront = true;
  List<QueryDocumentSnapshot> _words = [];
  int _totalCards = 0;
  int _currentIndex = 0;
  int _correctCount = 0;
  int _reviewedCount = 0;
  bool _isLoading = true;
  int _hardCount = 0;
  int _easyCount = 0;
  int _goodCount = 0;
  // Keep track of reviewed words
  final Set<String> _reviewedWordIds = {};

  // For the 'Tap to flip' hint
  bool _showFlipHint = true;
  late AnimationController _hintFadeController;
  late Animation<double> _hintFadeAnimation;

  // Add state variables for dropdowns at the top of the class
  String _orderMode = 'Algorithm';
  String _displayMode = 'Word First';
  final List<String> _orderOptions = [
    'Algorithm',
    'Random',
    'Hardest',
    'Newest',
    'Oldest',
    'A to Z',
    'Z to A'
  ];
  final List<String> _displayOptions = ['Translation First', 'Word First', 'Random'];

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
      final ownerId = widget.userId ?? FirebaseAuth.instance.currentUser!.uid;
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(ownerId)
          .collection('vocabLists')
          .doc(widget.listId)
          .collection('words')
          .get();

      setState(() {
        _totalCards = snapshot.docs.length;
        // Filter out already reviewed words unless in a non-hardness sorting mode
        _words = _orderMode == 'Hardest' || _orderMode == 'Algorithm'
            ? snapshot.docs.where((doc) => !_reviewedWordIds.contains(doc.id)).toList()
            : snapshot.docs;
        
        // If all words have been reviewed and in Hardest/Algorithm mode, reset the review cycle
        if (_words.isEmpty && (_orderMode == 'Hardest' || _orderMode == 'Algorithm')) {
          _reviewedWordIds.clear();
          _words = snapshot.docs;
        }
        
        // Apply initial order mode
        if (_orderMode == 'Random') {
          _words.shuffle();
        } else if (_orderMode == 'Hardest') {
          _words.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            final aHard = (aData['hardness'] ?? 0).toDouble();
            final bHard = (bData['hardness'] ?? 0).toDouble();
            if (aHard != bHard) {
              return bHard.compareTo(aHard);
            }
            return wordTarget(aData).compareTo(wordTarget(bData));
          });
        } else if (_orderMode == 'Algorithm') {
          _words.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            final aHard = (aData['hardness'] ?? 0).toDouble();
            final bHard = (bData['hardness'] ?? 0).toDouble();
            if (aHard != bHard) {
              return bHard.compareTo(aHard);
            }
            return wordTarget(aData).compareTo(wordTarget(bData));
          });
          int n = _words.length;
          int topN = (n * 0.1).ceil();
          if (topN > 1) {
            final topHardest = _words.sublist(0, topN)..shuffle();
            final rest = _words.sublist(topN);
            _words = [...topHardest, ...rest];
          }
        } else if (_orderMode == 'Newest') {
          _words.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            final aTime = (aData['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
            final bTime = (bData['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
            return bTime.compareTo(aTime);
          });
        } else if (_orderMode == 'Oldest') {
          _words.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            final aTime = (aData['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
            final bTime = (bData['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
            return aTime.compareTo(bTime);
          });
        } else if (_orderMode == 'A to Z') {
          _words.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            return wordTarget(aData).compareTo(wordTarget(bData));
          });
        } else if (_orderMode == 'Z to A') {
          _words.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            return wordTarget(bData).compareTo(wordTarget(aData));
          });
        }
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading words: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Map<String, dynamic>? get currentWord {
    if (_words.isEmpty || _currentIndex >= _words.length) return null;
    return _words[_currentIndex].data() as Map<String, dynamic>;
  }

  void _handleDifficultySelection(String difficulty) async {
    if (_words.isEmpty || _currentIndex >= _words.length) return;
    final wordDoc = _words[_currentIndex];
    final wordId = wordDoc.id;
    _reviewedWordIds.add(wordId);
    final ownerId = widget.userId ?? FirebaseAuth.instance.currentUser!.uid;
    double oldHardness = 0;
    try {
      oldHardness = (wordDoc['hardness'] ?? 0).toDouble();
    } catch (_) {
      oldHardness = 0;
    }
    double newHardness = oldHardness;
    if (difficulty == 'Easy') {
      newHardness = (oldHardness - 1.0).clamp(0, 20);
      _easyCount++;
    } else if (difficulty == 'Good') {
      newHardness = (oldHardness - 0.5).clamp(0, 20);
      _goodCount++;
    } else if (difficulty == 'Hard') {
      newHardness = (oldHardness + 1.5).clamp(0, 20);
      _hardCount++;
    }
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(ownerId)
          .collection('vocabLists')
          .doc(widget.listId)
          .collection('words')
          .doc(wordId)
          .update({'hardness': newHardness});
      // --- Add/update activityDates for streak tracking ---
      final now = DateTime.now();
      final today = "${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
      final userDoc = FirebaseFirestore.instance.collection('users').doc(ownerId);
      await userDoc.set({
        'activityDates': FieldValue.arrayUnion([today]),
        'dailyPracticeCounts.$today': FieldValue.increment(1),
      }, SetOptions(merge: true));
      await FirebaseFirestore.instance
        .collection('users')
        .doc(ownerId)
        .collection('vocabLists')
        .doc(widget.listId)
        .update({'lastAccessed': FieldValue.serverTimestamp()});
      await _loadWords();
      setState(() {
        _reviewedCount++;
        if (difficulty != 'Hard') {
          _correctCount++;
        }
        int nextIndex = (_currentIndex + 1) % _words.length;
        while (nextIndex != _currentIndex && _words[nextIndex].id == wordId) {
          nextIndex = (nextIndex + 1) % _words.length;
        }
        _currentIndex = nextIndex;
        _isShowingFront = true;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update difficulty: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _handleCardTap() {
    setState(() => _isShowingFront = !_isShowingFront);
    if (_showFlipHint) {
      _hintFadeController.forward();
      setState(() => _showFlipHint = false);
    }
  }

  bool _shouldShowTranslation() {
    if (_displayMode == 'Random') {
      // For random mode, use the current word's hash to determine display consistently
      final wordHash = wordTarget(currentWord ?? {}).hashCode;
      return (_isShowingFront && wordHash % 2 == 0) || (!_isShowingFront && wordHash % 2 == 1);
    } else if (_displayMode == 'Word First') {
      return _isShowingFront;
    } else if (_displayMode == 'Translation First') {
      return !_isShowingFront;
    }
    return _isShowingFront; // Default fallback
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
            final ownerId = widget.userId ?? FirebaseAuth.instance.currentUser!.uid;
              await FirebaseFirestore.instance
                  .collection('users')
                .doc(ownerId)
                  .collection('vocabLists')
                  .doc(widget.listId)
                  .update({
                'totalReviews': FieldValue.increment(1),
              });
            if (mounted) {
              Navigator.pushReplacement(
                context,
                PageRouteBuilder(
                  pageBuilder: (context, animation, secondaryAnimation) => DebriefScreen(
                    listId: widget.listId,
                    listTitle: widget.listTitle,
                    reviewedCount: _reviewedCount,
                    hardCount: _hardCount,
                    easyCount: _easyCount,
                    goodCount: _goodCount,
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
                    'No words to review',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey.shade600,
                    ),
                  ),
                )
              : Stack(
                  children: [
                    // Main content
                    Column(
                      children: [
                        // Stats bar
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
                              _buildStatItem('Cards', '$_totalCards'),
                              _buildStatItem('Reviewed', '$_reviewedCount'),
                              _buildStatItem('Correct', '$_correctCount'),
                            ],
                          ),
                        ),
                        // Filters: each filter is a Column (label above dropdown, centered), both in a Row spaced evenly
                        Container(
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  const Text('Order:'),
                                  SizedBox(
                                    width: 120,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        border: Border.all(color: Colors.grey.shade300, width: 1),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      child: DropdownButton<String>(
                                        value: _orderMode,
                                        isExpanded: true,
                                        underline: const SizedBox(),
                                        items: _orderOptions.map((String value) {
                                          return DropdownMenuItem<String>(
                                            value: value,
                                            child: Text(value),
                                          );
                                        }).toList(),
                                        onChanged: (String? newValue) {
                                          if (newValue != null) {
                                            setState(() {
                                              _orderMode = newValue;
                                              _currentIndex = 0;
                                              _isShowingFront = true;
                                              if (_orderMode == 'Random') {
                                                _words.shuffle();
                                              } else if (_orderMode == 'Hardest') {
                                                _words.sort((a, b) {
                                                  final aData = a.data() as Map<String, dynamic>;
                                                  final bData = b.data() as Map<String, dynamic>;
                                                  final aHard = (aData['hardness'] ?? 0).toDouble();
                                                  final bHard = (bData['hardness'] ?? 0).toDouble();
                                                  if (aHard != bHard) {
                                                    return bHard.compareTo(aHard);
                                                  }
                                                  return wordTarget(aData).compareTo(wordTarget(bData));
                                                });
                                              } else if (_orderMode == 'Algorithm') {
                                                _words.sort((a, b) {
                                                  final aData = a.data() as Map<String, dynamic>;
                                                  final bData = b.data() as Map<String, dynamic>;
                                                  final aHard = (aData['hardness'] ?? 0).toDouble();
                                                  final bHard = (bData['hardness'] ?? 0).toDouble();
                                                  if (aHard != bHard) {
                                                    return bHard.compareTo(aHard);
                                                  }
                                                  return wordTarget(aData).compareTo(wordTarget(bData));
                                                });
                                                int n = _words.length;
                                                int topN = (n * 0.1).ceil();
                                                if (topN > 1) {
                                                  final topHardest = _words.sublist(0, topN)..shuffle();
                                                  final rest = _words.sublist(topN);
                                                  _words = [...topHardest, ...rest];
                                                }
                                              } else if (_orderMode == 'Newest') {
                                                _words.sort((a, b) {
                                                  final aData = a.data() as Map<String, dynamic>;
                                                  final bData = b.data() as Map<String, dynamic>;
                                                  final aTime = (aData['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
                                                  final bTime = (bData['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
                                                  return bTime.compareTo(aTime);
                                                });
                                              } else if (_orderMode == 'Oldest') {
                                                _words.sort((a, b) {
                                                  final aData = a.data() as Map<String, dynamic>;
                                                  final bData = b.data() as Map<String, dynamic>;
                                                  final aTime = (aData['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
                                                  final bTime = (bData['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
                                                  return aTime.compareTo(bTime);
                                                });
                                              } else if (_orderMode == 'A to Z') {
                                                _words.sort((a, b) {
                                                  final aData = a.data() as Map<String, dynamic>;
                                                  final bData = b.data() as Map<String, dynamic>;
                                                  return wordTarget(aData).compareTo(wordTarget(bData));
                                                });
                                              } else if (_orderMode == 'Z to A') {
                                                _words.sort((a, b) {
                                                  final aData = a.data() as Map<String, dynamic>;
                                                  final bData = b.data() as Map<String, dynamic>;
                                                  return wordTarget(bData).compareTo(wordTarget(aData));
                                                });
                                              }
                                            });
                                          }
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  const Text('Display:'),
                                  SizedBox(
                                    width: 170,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        border: Border.all(color: Colors.grey.shade300, width: 1),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      child: DropdownButton<String>(
                                        value: _displayMode,
                                        isExpanded: true,
                                        underline: const SizedBox(),
                                        items: _displayOptions.map((String value) {
                                          return DropdownMenuItem<String>(
                                            value: value,
                                            child: Text(value),
                                          );
                                        }).toList(),
                                        onChanged: (String? newValue) {
                                          if (newValue != null) {
                                            setState(() {
                                              _displayMode = newValue;
                                            });
                                          }
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 16.0),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.start,
                              children: [
                                const SizedBox(height: 70),
                                GestureDetector(
                                  onTap: _handleCardTap,
                                  child: Center(
                                    child: AspectRatio(
                                      aspectRatio: 3 / 2.2,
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
                                            child: Stack(
                                              children: [
                                                // Difficulty rating in top right
                                                Positioned(
                                                  top: 0,
                                                  right: 0,
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: Colors.blue.shade50,
                                                      borderRadius: BorderRadius.circular(10),
                                                    ),
                                                    child: Text(
                                                      (currentWord?['hardness'] ?? '-').toString(),
                                                      style: TextStyle(
                                                        fontSize: 14,
                                                        fontWeight: FontWeight.bold,
                                                        color: Colors.blue.shade700,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                // Main card content
                                                Center(
                                                  child: Column(
                                                    mainAxisAlignment: MainAxisAlignment.center,
                                                    children: [
                                                      if (currentWord?['isVerb'] ?? false)
                                                        _shouldShowTranslation()
                                                          // Front: translation only
                                                          ? Text(
                                                              wordNative(currentWord ?? {}),
                                                              style: const TextStyle(
                                                                fontSize: 32,
                                                                fontWeight: FontWeight.w500,
                                                              ),
                                                              textAlign: TextAlign.center,
                                                            )
                                                          // Back: verb forms only
                                                          : Column(
                                                              mainAxisAlignment: MainAxisAlignment.center,
                                                              crossAxisAlignment: CrossAxisAlignment.center,
                                                              children: [
                                                                _buildTenseColumn('Past', currentWord?['past']),
                                                                const SizedBox(height: 12),
                                                                _buildTenseColumn('Present', currentWord?['present']),
                                                                const SizedBox(height: 12),
                                                                _buildTenseColumn('Future', currentWord?['future']),
                                                              ],
                                                            )
                                                      else if (_shouldShowTranslation())
                                                        Text(
                                                          wordTarget(currentWord ?? {}),
                                                          style: const TextStyle(
                                                            fontSize: 32,
                                                            fontWeight: FontWeight.bold,
                                                          ),
                                                          textAlign: TextAlign.center,
                                                        )
                                                      else
                                                        Text(
                                                          wordNative(currentWord ?? {}),
                                                          style: const TextStyle(
                                                            fontSize: 32,
                                                            fontWeight: FontWeight.w500,
                                                          ),
                                                          textAlign: TextAlign.center,
                                                        ),
                                                      const SizedBox(height: 24),
                                                    ],
                                                  ),
                                                ),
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
                      ],
                    ),
                    // Floating difficulty buttons (bigger, closer, not touching)
                    // Easy (anchor)
                    Positioned(
                      bottom: 24,
                      right: 20,
                      child: _buildCircleDifficultyButton(
                        label: 'Easy',
                        color: Colors.green,
                        size: 100,
                        isBold: true,
                      ),
                    ),
                    // Hard (bottom edge aligned with Easy, right edge spaced)
                    Positioned(
                      bottom: 24,
                      right: 130,
                      child: _buildCircleDifficultyButton(
                        label: 'Hard',
                        color: Colors.red,
                        size: 90,
                      ),
                    ),
                    // Good (right edge aligned with Easy, bottom edge spaced)
                    Positioned(
                      bottom: 134,
                      right: 20,
                      child: _buildCircleDifficultyButton(
                        label: 'Good',
                        color: Colors.blue,
                        size: 90,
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

  Widget _buildCircleDifficultyButton({
    required String label,
    required Color color,
    required double size,
    bool isBold = false,
  }) {
    return GestureDetector(
      onTap: () => _handleDifficultySelection(label),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: Colors.white,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            fontSize: isBold ? 22 : 18,
          ),
        ),
      ),
    );
  }
} 