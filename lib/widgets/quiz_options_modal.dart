import 'package:flutter/material.dart';
import '../screens/quiz_screen.dart';
import '../models/enums.dart';
import '../theme/app_theme.dart';

class QuizOptionsModal extends StatefulWidget {
  final String listId;
  final String listTitle;
  final String? userId;

  const QuizOptionsModal({
    super.key,
    required this.listId,
    required this.listTitle,
    this.userId,
  });

  @override
  State<QuizOptionsModal> createState() => _QuizOptionsModalState();
}

class _QuizOptionsModalState extends State<QuizOptionsModal> {
  WordSortOption _orderMode = WordSortOption.random;
  QuizDisplayMode _displayMode = QuizDisplayMode.wordFirst;
  QuizMode _quizMode = QuizMode.singlePass;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Quiz Options',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            // Order Mode Dropdown
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Order',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.grey.shade200,
                      width: 1,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: DropdownButton<WordSortOption>(
                    value: _orderMode,
                    isExpanded: true,
                    underline: const SizedBox(),
                    items: WordSortOption.values.map((WordSortOption value) {
                      return DropdownMenuItem<WordSortOption>(
                        value: value,
                        child: Text(value.displayName),
                      );
                    }).toList(),
                    onChanged: (WordSortOption? newValue) {
                      if (newValue != null) {
                        setState(() => _orderMode = newValue);
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Display Mode Dropdown
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Display',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.grey.shade200,
                      width: 1,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: DropdownButton<QuizDisplayMode>(
                    value: _displayMode,
                    isExpanded: true,
                    underline: const SizedBox(),
                    items: QuizDisplayMode.values.map((QuizDisplayMode value) {
                      return DropdownMenuItem<QuizDisplayMode>(
                        value: value,
                        child: Text(value.displayName),
                      );
                    }).toList(),
                    onChanged: (QuizDisplayMode? newValue) {
                      if (newValue != null) {
                        setState(() => _displayMode = newValue);
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Quiz Mode Dropdown
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Mode',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.grey.shade200,
                      width: 1,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: DropdownButton<QuizMode>(
                    value: _quizMode,
                    isExpanded: true,
                    underline: const SizedBox(),
                    items: QuizMode.values.map((QuizMode value) {
                      return DropdownMenuItem<QuizMode>(
                        value: value,
                        child: Text(value.displayName),
                      );
                    }).toList(),
                    onChanged: (QuizMode? newValue) {
                      if (newValue != null) {
                        setState(() => _quizMode = newValue);
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            // Start Quiz Button
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => QuizScreen(
                      listId: widget.listId,
                      listTitle: widget.listTitle,
                      orderMode: _orderMode,
                      displayMode: _displayMode,
                      quizMode: _quizMode,
                      userId: widget.userId,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.play_arrow),
              label: const Text(
                'Start Quiz',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.mint,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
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