import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'list_details_screen.dart';
import '../theme/app_theme.dart';

class DebriefScreen extends StatelessWidget {
  final String listId;
  final String listTitle;
  final int reviewedCount;
  final int againCount;
  final int hardCount;
  final int easyCount;
  final int goodCount;

  const DebriefScreen({
    super.key,
    required this.listId,
    required this.listTitle,
    required this.reviewedCount,
    this.againCount = 0,
    required this.hardCount,
    required this.easyCount,
    required this.goodCount,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Review Complete'),
        centerTitle: true,
        automaticallyImplyLeading: false,
      ),
      body: FutureBuilder<DocumentSnapshot>(
        // Cross-list decks (Daily Smart Review) have no single list.
        future: listId.isEmpty
            ? null
            : FirebaseFirestore.instance
            .collection('users')
            .doc(FirebaseAuth.instance.currentUser?.uid)
            .collection('vocabLists')
            .doc(listId)
            .get(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data?.data() as Map<String, dynamic>?;
          final totalReviews = data?['totalReviews'] ?? 0;

          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  listTitle,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'This Review',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),
                        _buildStatRow('Cards Reviewed', reviewedCount.toString()),
                        const Divider(),
                        _buildStatRow("Didn't know", againCount.toString(), color: AppTheme.coral),
                        _buildStatRow('Hard', hardCount.toString(), color: AppTheme.amber),
                        _buildStatRow('Good', goodCount.toString(), color: AppTheme.indigo),
                        _buildStatRow('Easy', easyCount.toString(), color: AppTheme.mint),
                      ],
                    ),
                  ),
                ),
                if (listId.isNotEmpty) ...[
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Reviews',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),
                        _buildStatRow('Times Reviewed', totalReviews.toString()),
                      ],
                    ),
                  ),
                ),
                ],
                const Spacer(),
                Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.indigo,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                    ),
                    child: Text(listId.isEmpty ? 'Done' : 'Back to List'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatRow(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 16),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
} 