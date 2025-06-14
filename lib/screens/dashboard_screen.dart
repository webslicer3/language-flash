import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: FutureBuilder<int>(
                    future: _getStreak(user?.uid),
                    builder: (context, snapshot) {
                      final streak = snapshot.data ?? 0;
                      return _StatCard(
                        title: 'Streak',
                        value: streak.toString(),
                        subtitle: 'days',
                      );
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _StatCard(
                    title: 'Learning Stats',
                    value: '14 learned\n36 reviewed',
                    isMultiLine: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _SectionCard(
              title: 'My Lists (Recent)',
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('users')
                    .doc(user?.uid)
                    .collection('vocabLists')
                    .orderBy('lastAccessed', descending: true)
                    .limit(3)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text('Error loading lists');
                  }
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8.0),
                      child: Text('No recent lists', style: TextStyle(fontSize: 16, color: Colors.black54)),
                    );
                  }
                  return Column(
                    children: snapshot.data!.docs.map((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      final language = data['language'] ?? '';
                      final title = data['title'] ?? '';
                      final flag = _languageFlag(language);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Text(flag, style: const TextStyle(fontSize: 28)),
                        title: Text(language, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                        subtitle: Text(title, style: const TextStyle(fontSize: 15)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          // TODO: Navigate to list details
                        },
                      );
                    }).toList(),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _SectionCard(
                    title: 'Friends',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        _FriendRow(emoji: '👩', name: 'Laura', detail: '10 words today'),
                        SizedBox(height: 8),
                        _FriendRow(emoji: '👦', name: 'Adam', detail: '3 days streak'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _SectionCard(
                    title: 'Suggested community lists',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        _CommunityListRow(flag: '🇬🇷', language: 'Greek', detail: 'Basic Phrases'),
                        SizedBox(height: 8),
                        _CommunityListRow(flag: '🇪🇸', language: 'Spanish', detail: 'At the airport'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Community Lists',
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: Text('Coming soon...', style: TextStyle(fontSize: 16, color: Colors.black54)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _languageFlag(String language) {
    // Add more as needed
    switch (language) {
      case 'German':
        return '🇩🇪';
      case 'French':
        return '🇫🇷';
      case 'Greek':
        return '🇬🇷';
      case 'Spanish':
        return '🇪🇸';
      default:
        return '🌐';
    }
  }

  Future<int> _getStreak(String? uid) async {
    if (uid == null) return 0;
    final userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    final data = userDoc.data();
    if (data == null || data['activityDates'] == null) return 0;
    final List<dynamic> dates = data['activityDates'];
    if (dates.isEmpty) return 0;
    // Convert to DateTime and sort descending
    final dateList = dates.map((d) => DateTime.parse(d)).toList()..sort((a, b) => b.compareTo(a));
    final now = DateTime.now();
    int streak = 0;
    DateTime day = DateTime(now.year, now.month, now.day);
    for (var d in dateList) {
      final dDay = DateTime(d.year, d.month, d.day);
      if (dDay == day) {
        streak++;
        day = day.subtract(const Duration(days: 1));
      } else if (dDay.isBefore(day)) {
        break;
      }
    }
    return streak;
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final String? subtitle;
  final bool isMultiLine;
  const _StatCard({
    required this.title,
    required this.value,
    this.subtitle,
    this.isMultiLine = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 4,
      shadowColor: Colors.black12,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: const TextStyle(fontSize: 17, color: Colors.black54, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            isMultiLine
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: value.split('\n').map((line) => Text(line, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))).toList(),
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(value, style: const TextStyle(fontSize: 38, fontWeight: FontWeight.bold)),
                      if (subtitle != null) ...[
                        const SizedBox(width: 4),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(subtitle!, style: const TextStyle(fontSize: 17, color: Colors.black54)),
                        ),
                      ],
                    ],
                  ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 4,
      shadowColor: Colors.black12,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _FriendRow extends StatelessWidget {
  final String emoji;
  final String name;
  final String detail;
  const _FriendRow({required this.emoji, required this.name, required this.detail});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 26)),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            Text(detail, style: const TextStyle(fontSize: 14, color: Colors.black54)),
          ],
        ),
      ],
    );
  }
}

class _CommunityListRow extends StatelessWidget {
  final String flag;
  final String language;
  final String detail;
  const _CommunityListRow({required this.flag, required this.language, required this.detail});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(flag, style: const TextStyle(fontSize: 26)),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(language, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            Text(detail, style: const TextStyle(fontSize: 14, color: Colors.black54)),
          ],
        ),
      ],
    );
  }
} 