import 'package:flutter/material.dart';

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
    final percentage = (correctCount / totalQuestions * 100).round();
    final isPerfect = correctCount == totalQuestions;
    final isGood = percentage >= 80;
    final isOkay = percentage >= 60;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiz Complete'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        centerTitle: true,
        automaticallyImplyLeading: false,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Score circle
            Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isPerfect
                    ? Colors.green.shade50
                    : isGood
                        ? Colors.blue.shade50
                        : isOkay
                            ? Colors.orange.shade50
                            : Colors.red.shade50,
                border: Border.all(
                  color: isPerfect
                      ? Colors.green.shade200
                      : isGood
                          ? Colors.blue.shade200
                          : isOkay
                              ? Colors.orange.shade200
                              : Colors.red.shade200,
                  width: 2,
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$percentage%',
                      style: TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                        color: isPerfect
                            ? Colors.green.shade700
                            : isGood
                                ? Colors.blue.shade700
                                : isOkay
                                    ? Colors.orange.shade700
                                    : Colors.red.shade700,
                      ),
                    ),
                    Text(
                      '$correctCount/$totalQuestions',
                      style: TextStyle(
                        fontSize: 18,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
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
                    ? Colors.green.shade700
                    : isGood
                        ? Colors.blue.shade700
                        : isOkay
                            ? Colors.orange.shade700
                            : Colors.red.shade700,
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
                          : 'Don\'t give up, keep practicing!',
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
                backgroundColor: Colors.blue,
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