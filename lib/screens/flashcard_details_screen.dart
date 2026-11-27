import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:languageflash/screens/debrief_screen.dart';
import 'package:languageflash/utils/word_fields.dart';
import '../models/deck_word.dart';
import '../services/example_service.dart';
import '../services/review_service.dart';
import '../services/tts_service.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import '../widgets/flip_card.dart';
import '../widgets/swipeable_card_deck.dart';

class FlashcardDetailsScreen extends StatefulWidget {
  final String listId;
  final String listTitle;
  final String? userId;

  /// Optional pre-built deck (e.g. Daily Smart Review across several lists).
  /// When given, the screen doesn't load a list; each word carries its own
  /// owner/list path and ratings persist there.
  final List<DeckWord>? deck;

  const FlashcardDetailsScreen({
    super.key,
    required this.listId,
    required this.listTitle,
    this.userId,
    this.deck,
  });

  @override
  State<FlashcardDetailsScreen> createState() => _FlashcardDetailsScreenState();
}

class _FlashcardDetailsScreenState extends State<FlashcardDetailsScreen> {
  // V2: the hint gained "down = didn't know", so show it again once.
  static const String _swipeHintPrefKey = 'flashcardSwipeHintCountV2';

  /// An "again" card comes back this many cards later in the same session.
  static const int _relearnGap = 4;
  static const int _swipeHintTarget = 3;

  bool _isShowingFront = true;
  List<DeckWord> _words = [];
  int _totalCards = 0;
  int _currentIndex = 0;
  int _correctCount = 0;
  int _reviewedCount = 0;
  bool _isLoading = true;
  int _againCount = 0;
  int _hardCount = 0;
  int _easyCount = 0;
  int _goodCount = 0;
  bool _writeErrorShown = false;

  // Hints
  bool _showFlipHint = true;
  int _swipeHintCount = _swipeHintTarget; // hidden until prefs load

  // Example sentences: words whose example the user has opened / is loading.
  final Set<String> _shownExamples = {};
  final Set<String> _loadingExamples = {};

  String _orderMode = 'Algorithm';
  String _displayMode = 'Word First';
  final List<String> _orderOptions = [
    'Algorithm',
    'Random',
    'Hardest',
    'Newest',
    'Oldest',
    'A to Z',
    'Z to A',
  ];
  final List<String> _displayOptions = [
    'Translation First',
    'Word First',
    'Random',
  ];

  bool get _isDeckMode => widget.deck != null;
  String get _ownerId =>
      widget.userId ?? FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _loadWords();
    _loadSwipeHint();
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted && _showFlipHint) setState(() => _showFlipHint = false);
    });
  }

  @override
  void dispose() {
    // Flush any batched practice-count writes before leaving the screen.
    if (_words.isNotEmpty) ReviewService.flush(_words.first);
    super.dispose();
  }

  Future<void> _loadSwipeHint() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() => _swipeHintCount = prefs.getInt(_swipeHintPrefKey) ?? 0);
    } catch (_) {}
  }

  Future<void> _bumpSwipeHint() async {
    if (_swipeHintCount >= _swipeHintTarget) return;
    setState(() => _swipeHintCount++);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_swipeHintPrefKey, _swipeHintCount);
    } catch (_) {}
  }

  Future<void> _loadWords() async {
    if (_isDeckMode) {
      final words = List<DeckWord>.from(widget.deck!);
      setState(() {
        _totalCards = words.length;
        _words = _applyOrder(words, _orderMode);
        _isLoading = false;
      });
      return;
    }
    try {
      final listRef = FirebaseFirestore.instance
          .collection('users')
          .doc(_ownerId)
          .collection('vocabLists')
          .doc(widget.listId);
      final results = await Future.wait([
        listRef.get(),
        listRef.collection('words').get(),
      ]);
      final listData =
          (results[0] as DocumentSnapshot<Map<String, dynamic>>).data() ?? {};
      final wordsSnap = results[1] as QuerySnapshot<Map<String, dynamic>>;
      final words =
          wordsSnap.docs
              .map(
                (d) => DeckWord.fromDoc(
                  d,
                  ownerId: _ownerId,
                  listId: widget.listId,
                  listTitle: widget.listTitle,
                  language: listData['language'] as String?,
                  languageCode: listData['languageCode'] as String?,
                ),
              )
              .toList();
      if (!mounted) return;
      setState(() {
        _totalCards = words.length;
        _words = _applyOrder(words, _orderMode);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading words: $e'),
          backgroundColor: AppTheme.coral,
        ),
      );
    }
  }

  /// The single source of ordering logic (initial load, dropdown changes and
  /// the start of each new pass through the deck).
  List<DeckWord> _applyOrder(List<DeckWord> input, String mode) {
    final words = List<DeckWord>.from(input);
    int byHardness(DeckWord a, DeckWord b) {
      final h = b.hardness.compareTo(a.hardness);
      if (h != 0) return h;
      return wordTarget(a.data).compareTo(wordTarget(b.data));
    }

    switch (mode) {
      case 'Random':
        words.shuffle();
        break;
      case 'Hardest':
        words.sort(byHardness);
        break;
      case 'Algorithm':
        // FSRS: most overdue first; light shuffle of the head for variety.
        words.sort((a, b) => a.dueMs.compareTo(b.dueMs));
        final topN = (words.length * 0.1).ceil();
        if (topN > 1) {
          final top = words.sublist(0, topN)..shuffle();
          return [...top, ...words.sublist(topN)];
        }
        break;
      case 'Newest':
        words.sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
        break;
      case 'Oldest':
        words.sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
        break;
      case 'A to Z':
        words.sort((a, b) => wordTarget(a.data).compareTo(wordTarget(b.data)));
        break;
      case 'Z to A':
        words.sort((a, b) => wordTarget(b.data).compareTo(wordTarget(a.data)));
        break;
    }
    return words;
  }

  DeckWord? get _current =>
      _words.isEmpty ? null : _words[_currentIndex % _words.length];

  DeckWord? get _next {
    if (_words.isEmpty) return null;
    if (_words.length == 1) return _words.first;
    final i = _currentIndex + 1;
    // At the end of a pass the order is re-applied, so we can't know the
    // exact next card; the first card of the current order is a good preview.
    return _words[i % _words.length];
  }

  void _onSwiped(SwipeDirection dir) {
    final word = _current;
    if (word == null) return;
    final rating = switch (dir) {
      SwipeDirection.right => Rating.easy,
      SwipeDirection.left => Rating.hard,
      SwipeDirection.up => Rating.good,
      SwipeDirection.down => Rating.again,
    };

    // Optimistic: FSRS schedules and updates the word locally, persistence
    // runs in the background.
    ReviewService.recordReview(word, rating, onError: _onWriteError);

    setState(() {
      switch (rating) {
        case Rating.again:
          _againCount++;
          // Relearn: show it again a few cards later in this session.
          if (_words.length > 1) {
            final at = (_currentIndex + 1 + _relearnGap).clamp(0, _words.length);
            _words.insert(at, word);
          }
          break;
        case Rating.easy:
          _easyCount++;
          break;
        case Rating.good:
          _goodCount++;
          break;
        case Rating.hard:
          _hardCount++;
          break;
      }
      _reviewedCount++;
      if (rating.recalled) _correctCount++;

      final next = _currentIndex + 1;
      if (next >= _words.length) {
        // New pass: re-order with the updated hardness values.
        // Drop relearn duplicates before re-ordering.
        final seen = <String>{};
        final unique = _words.where((w) => seen.add(w.deckKey)).toList();
        final reordered = _applyOrder(unique, _orderMode);
        if (reordered.length > 1 && reordered.first.deckKey == word.deckKey) {
          reordered.add(reordered.removeAt(0));
        }
        _words = reordered;
        _currentIndex = 0;
      } else {
        _currentIndex = next;
      }
      _isShowingFront = true;
    });
    _bumpSwipeHint();
  }

  void _onWriteError(Object e) {
    if (!mounted || _writeErrorShown) return;
    _writeErrorShown = true;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          "Couldn't sync some reviews. They'll retry when you're back online.",
        ),
        duration: Duration(seconds: 3),
      ),
    );
  }

  void _handleCardTap() {
    HapticFeedback.selectionClick();
    setState(() {
      _isShowingFront = !_isShowingFront;
      _showFlipHint = false;
    });
  }

  /// Same semantics the screen has always had: for non-verbs `true` means the
  /// face shows the target word; for verbs `true` means the native meaning and
  /// `false` the tense forms.
  bool _faceFlag(DeckWord word, bool isFront) {
    switch (_displayMode) {
      case 'Random':
        final odd = wordTarget(word.data).hashCode % 2 == 1;
        return isFront ? !odd : odd;
      case 'Translation First':
        return !isFront;
      case 'Word First':
      default:
        return isFront;
    }
  }

  Future<void> _exit() async {
    if (!_isDeckMode) {
      FirebaseFirestore.instance
          .collection('users')
          .doc(_ownerId)
          .collection('vocabLists')
          .doc(widget.listId)
          .update({'totalReviews': FieldValue.increment(1)})
          .catchError(
            (Object e) => debugPrint('totalReviews update failed: $e'),
          );
    }
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: Motion.slow,
        reverseTransitionDuration: Motion.base,
        pageBuilder:
            (context, animation, secondaryAnimation) => DebriefScreen(
              listId: _isDeckMode ? '' : widget.listId,
              listTitle: widget.listTitle,
              reviewedCount: _reviewedCount,
              againCount: _againCount,
              hardCount: _hardCount,
              easyCount: _easyCount,
              goodCount: _goodCount,
            ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Motion.enter,
            reverseCurve: Motion.exit,
          );
          return SlideTransition(
            position: Tween(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          );
        },
        fullscreenDialog: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.listTitle),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _exit,
        ),
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _words.isEmpty
              ? const Center(
                child: Text(
                  'No words to review',
                  style: TextStyle(fontSize: 18, color: AppTheme.inkMuted),
                ),
              )
              : Column(
                children: [
                  _buildControls(),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: 0.72,
                          child: _buildDeck(),
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 30,
                          child: AnimatedOpacity(
                            opacity: _showFlipHint ? 1.0 : 0.0,
                            duration: Motion.slow,
                            curve: Motion.enter,
                            child: const Center(
                              child: Text(
                                'Tap to flip',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: AppTheme.inkMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                        _buildSwipeHint(),
                      ],
                    ),
                  ),
                ],
              ),
    );
  }

  Widget _buildDeck() {
    final word = _current!;
    final next = _next;
    return SwipeableCardDeck(
      topId: '${word.deckKey}#$_reviewedCount',
      onTap: _handleCardTap,
      onSwiped: _onSwiped,
      topCard: FlipCard(
        key: ValueKey('${word.deckKey}#$_reviewedCount'),
        showBack: !_isShowingFront,
        front: _buildFace(word, isFront: true, interactive: true),
        back: _buildFace(word, isFront: false, interactive: true),
      ),
      // The under-card always renders its front face.
      nextCard:
          next == null
              ? null
              : _buildFace(next, isFront: true, interactive: false),
    );
  }

  Widget _buildSwipeHint() {
    final visible = _swipeHintCount < _swipeHintTarget;
    return AnimatedSize(
      duration: Motion.slow,
      curve: Motion.enter,
      child:
          !visible
              ? const SizedBox(width: double.infinity)
              : Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.ink.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: AppTheme.shadowLifted,
                    ),
                    child: const Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        _HintChip(
                          icon: Icons.arrow_downward_rounded,
                          label: "Didn't know",
                          color: AppTheme.coralMid,
                        ),
                        _HintChip(
                          icon: Icons.arrow_back_rounded,
                          label: 'Hard',
                          color: AppTheme.amber,
                        ),
                        _HintChip(
                          icon: Icons.arrow_upward_rounded,
                          label: 'Good',
                          color: AppTheme.indigoMid,
                        ),
                        _HintChip(
                          icon: Icons.arrow_forward_rounded,
                          label: 'Easy',
                          color: AppTheme.mintMid,
                          iconAfter: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
    );
  }

  Widget _buildControls() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.hairline)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem('Cards', '$_totalCards'),
              _buildStatItem('Reviewed', '$_reviewedCount'),
              _buildStatItem('Correct', '$_correctCount'),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildDropdown(
                  label: 'Order',
                  value: _orderMode,
                  options: _orderOptions,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _orderMode = v;
                      _words = _applyOrder(_words, _orderMode);
                      _currentIndex = 0;
                      _isShowingFront = true;
                    });
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildDropdown(
                  label: 'Display',
                  value: _displayMode,
                  options: _displayOptions,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _displayMode = v);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDropdown({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
  }) {
    return Container(
      height: 44,
      padding: const EdgeInsets.only(left: 12, right: 6),
      decoration: BoxDecoration(
        color: AppTheme.indigoLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.indigoMid),
      ),
      child: Row(
        children: [
          Text(
            '$label ',
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.inkMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
          Expanded(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              underline: const SizedBox(),
              borderRadius: BorderRadius.circular(12),
              icon: const Icon(
                Icons.expand_more_rounded,
                color: AppTheme.indigoDark,
              ),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppTheme.indigoDark,
              ),
              items:
                  options
                      .map(
                        (v) => DropdownMenuItem<String>(
                          value: v,
                          child: Text(v, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFace(
    DeckWord word, {
    required bool isFront,
    required bool interactive,
  }) {
    final data = word.data;
    final isVerb = data['isVerb'] ?? false;
    final flag = _faceFlag(word, isFront);
    // Faces whose content is in the target language get the speaker.
    final showsTarget = isVerb ? !flag : flag;

    Widget content;
    if (isVerb) {
      content =
          flag
              ? _bigText(wordNative(data), FontWeight.w500)
              : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildTenseColumn('Past', data['past']),
                  const SizedBox(height: 12),
                  _buildTenseColumn('Present', data['present']),
                  const SizedBox(height: 12),
                  _buildTenseColumn('Future', data['future']),
                ],
              );
    } else {
      content =
          flag
              ? _bigText(wordTarget(data), FontWeight.w700)
              : _bigText(wordNative(data), FontWeight.w500);
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: AppTheme.shadowLifted,
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        children: [
          Row(
            children: [
              if (interactive && showsTarget)
                IconButton(
                  tooltip: 'Pronounce',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.volume_up_rounded,
                    color: AppTheme.indigo,
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    TtsService.instance.speak(
                      wordTarget(data),
                      languageCode: word.languageCode,
                      language: word.language,
                    );
                  },
                )
              else
                const SizedBox(height: 40),
              Expanded(
                child: (_isDeckMode && word.listTitle != null)
                    ? Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text(
                          word.listTitle!,
                          textAlign: TextAlign.right,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.indigoLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _formatHardness(data['hardness']),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.indigoDark,
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: content,
                  ),
                ),
              ),
            ),
          ),
          if (interactive && !isFront) _buildExample(word),
        ],
      ),
    );
  }

  String _formatHardness(dynamic h) {
    if (h == null) return '-';
    final d = (h as num).toDouble();
    return d == d.roundToDouble() ? d.toStringAsFixed(0) : d.toStringAsFixed(1);
  }

  Widget _buildExample(DeckWord word) {
    final key = word.deckKey;
    final shown = _shownExamples.contains(key);
    final loading = _loadingExamples.contains(key);
    final example = ExampleService.cached(word);

    Widget child;
    if (shown && example != null) {
      child = Container(
        key: const ValueKey('example'),
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.indigoLight,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              example.sentence,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppTheme.ink,
              ),
            ),
            if (example.translation.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                example.translation,
                style: const TextStyle(fontSize: 13, color: AppTheme.inkMuted),
              ),
            ],
          ],
        ),
      );
    } else if (loading) {
      child = const SizedBox(
        key: ValueKey('loading'),
        height: 40,
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    } else {
      child = TextButton.icon(
        key: const ValueKey('button'),
        onPressed: () => _showExample(word),
        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
        label: const Text('Show example'),
      );
    }
    return AnimatedSize(
      duration: Motion.base,
      curve: Motion.enter,
      child: AnimatedSwitcher(
        duration: Motion.fast,
        switchInCurve: Motion.enter,
        switchOutCurve: Motion.exit,
        child: child,
      ),
    );
  }

  Future<void> _showExample(DeckWord word) async {
    HapticFeedback.selectionClick();
    final key = word.deckKey;
    if (ExampleService.cached(word) != null) {
      setState(() => _shownExamples.add(key));
      return;
    }
    setState(() => _loadingExamples.add(key));
    try {
      await ExampleService.getOrCreate(word);
      if (!mounted) return;
      setState(() {
        _loadingExamples.remove(key);
        _shownExamples.add(key);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingExamples.remove(key));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e is ExampleUnavailable ? e.message : "Couldn't generate an example. Try again."),
        ),
      );
    }
  }

  Widget _bigText(String text, FontWeight weight) => Text(
    text,
    style: TextStyle(
      fontSize: 34,
      fontWeight: weight,
      color: AppTheme.ink,
      height: 1.2,
    ),
    textAlign: TextAlign.center,
  );

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.ink,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppTheme.inkMuted),
        ),
      ],
    );
  }

  Widget _buildTenseColumn(String label, String? value) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 14, color: AppTheme.inkMuted),
        ),
        const SizedBox(height: 4),
        Text(
          value ?? '-',
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w500,
            color: AppTheme.ink,
          ),
        ),
      ],
    );
  }
}

class _HintChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool iconAfter;

  const _HintChip({
    required this.icon,
    required this.label,
    required this.color,
    this.iconAfter = false,
  });

  @override
  Widget build(BuildContext context) {
    final iconW = Icon(icon, size: 18, color: color);
    final text = Text(
      label,
      style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 14),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children:
          iconAfter
              ? [text, const SizedBox(width: 4), iconW]
              : [iconW, const SizedBox(width: 4), text],
    );
  }
}
