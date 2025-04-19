import 'package:flutter/material.dart';

class VocabListCard extends StatelessWidget {
  final Map<String, dynamic> listData;
  final String listId;

  const VocabListCard({
    super.key,
    required this.listData,
    required this.listId,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8.0),
      child: InkWell(
        onTap: () {
          // TODO: Navigate to list detail screen
        },
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  listData['title'] as String,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
} 