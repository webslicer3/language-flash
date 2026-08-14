import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class QuizDebriefScreen extends StatelessWidget {
  final String listId;
  final String listTitle;
  final int totalQuestions;
  final int correctCount;

  const QuizDebriefScreen({
    super.key,
    required this.listId,
    required this.listTitle,
    required this.totalQuestions,
    required this.correctCount,
  });

  @override
  Widget build(BuildContext context) {
    // Guard against exiting with no questions answered (0/0 would be NaN).
    final fraction = totalQuestions > 0 ? correctCount / totalQuestions : 0.0;
    final percentage = (fraction * 100).round();
    final isPerfect = totalQuestions > 0 && correctCount == totalQuestions;
    final isGood = percentage >= 80;
    final isOkay = percentage >= 60;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiz Complete'),
        centerTitle: true,
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text(
              'Quiz Complete!',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'You got $correctCount out of $totalQuestions correct',
              style: const TextStyle(
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${(fraction * 100).toStringAsFixed(1)}%',
              style: TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.bold,
                color: fraction >= 0.7
                    ? AppTheme.mint
                    : fraction >= 0.4
                        ? AppTheme.amber
                        : AppTheme.coral,
              ),
            ),
            const SizedBox(height: 32),
            // Feedback message
            Text(
              isPerfect
                  ? 'Perfect!'
                  : isGood
                      ? 'Great job!'
                      : isOkay
                          ? 'Good effort!'
                          : 'Keep practicing!',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: isPerfect
                    ? AppTheme.mintDark
                    : isGood
                        ? AppTheme.indigoDark
                        : isOkay
                            ? AppTheme.amberDark
                            : AppTheme.coralDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isPerfect
                  ? 'You got every question right!'
                  : isGood
                      ? 'You\'re doing really well!'
                      : isOkay
                          ? 'You\'re making progress!'
                          : 'I expected better from you, really.',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            // Action buttons
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
              },
              icon: const Icon(Icons.arrow_back),
              label: const Text(
                'Back to List',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.indigo,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
} 