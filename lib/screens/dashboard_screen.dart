import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'list_details_screen.dart';
import 'home_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  _DashboardScreenState createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _streak = 0;
  bool _isLoading = true;
  int _wordsPractisedToday = 0;

  @override
  void initState() {
    super.initState();
    _loadStreakData();
  }

  Future<void> _loadStreakData() async {
    setState(() {
      _isLoading = true;
    });

    // Load cached streak data
    final prefs = await SharedPreferences.getInstance();
    final cachedStreak = prefs.getInt('streak') ?? 0;
    setState(() {
      _streak = cachedStreak;
      _isLoading = false;
    });

    // Fetch latest streak data and daily practice count from Firestore
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _streak = await _getStreak(user.uid);
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final data = userDoc.data();
      if (data != null && data['dailyPracticeCounts'] != null) {
        final Map counts = data['dailyPracticeCounts'];
        final now = DateTime.now();
        final today = "${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
        _wordsPractisedToday = counts[today]?.toInt() ?? 0;
      } else {
        _wordsPractisedToday = 0;
      }
    }

    // Update cache with latest data
    await prefs.setInt('streak', _streak);
  }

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
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    flex: 1,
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
                    flex: 2,
                    child: _StatCard(
                      title: 'Learning Stats',
                      valueWidget: RichText(
                        text: TextSpan(
                          style: const TextStyle(fontSize: 16, color: Colors.black),
                          children: [
                            const TextSpan(text: 'You have practised '),
                            TextSpan(
                              text: '$_wordsPractisedToday',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black),
                            ),
                            const TextSpan(text: ' words today!'),
                          ],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            _SectionCard(
              title: '',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 8, left: 0, right: 0, bottom: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('My Lists (Recent)', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.black)),
                        GestureDetector(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (context) => const HomeScreen()),
                            );
                          },
                          child: const Text(
                            'See all',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.blue,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 80,
                    child: StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('users')
                          .doc(user?.uid)
                          .collection('vocabLists')
                          .orderBy('lastAccessed', descending: true)
                          .limit(5)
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
                        final docs = snapshot.data!.docs;
                        return ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: docs.length,
                          separatorBuilder: (context, i) => const SizedBox(width: 12),
                          itemBuilder: (context, i) {
                            final data = docs[i].data() as Map<String, dynamic>;
                            final language = data['language'] ?? '';
                            final title = data['title'] ?? '';
                            final flag = _languageFlag(language);
                            return GestureDetector(
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) => ListDetailsScreen(
                                      listId: docs[i].id,
                                      listTitle: title,
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                width: 120,
                                height: 70,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFECEDEF),
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black12,
                                      blurRadius: 4,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(flag, style: const TextStyle(fontSize: 18)),
                                        const SizedBox(width: 2),
                                        Text(
                                          language,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Expanded(
                                      child: Text(
                                        title,
                                        style: const TextStyle(fontSize: 13, color: Colors.black),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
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
    switch (language.toLowerCase()) {
      case 'french':
        return '🇫🇷';
      case 'dutch':
        return '🇳🇱';
      case 'greek':
        return '🇬🇷';
      case 'spanish':
        return '🇪🇸';
      case 'german':
        return '🇩🇪';
      case 'italian':
        return '🇮🇹';
      case 'portuguese':
        return '🇵🇹';
      case 'russian':
        return '🇷🇺';
      case 'chinese':
        return '🇨🇳';
      case 'japanese':
        return '🇯🇵';
      case 'korean':
        return '🇰🇷';
      default:
        return '🌍';
    }
  }

  Future<int> _getStreak(String? uid) async {
    if (uid == null) return 0;
    final userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    final data = userDoc.data();
    if (data == null || data['activityDates'] == null) return 0;
    final List<dynamic> dates = data['activityDates'];
    if (dates.isEmpty) return 0;
    // Convert to DateTime and sort ascending
    final dateList = dates.map((d) => DateTime.parse(d)).toList()..sort();
    int maxStreak = 1;
    int currentStreak = 1;
    for (int i = 1; i < dateList.length; i++) {
      final prev = dateList[i - 1];
      final curr = dateList[i];
      if (curr.difference(prev).inDays == 1) {
        currentStreak++;
        if (currentStreak > maxStreak) {
          maxStreak = currentStreak;
        }
      } else if (curr.difference(prev).inDays == 0) {
        // Same day, ignore
        continue;
      } else {
        currentStreak = 1;
      }
    }
    return maxStreak;
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final String? subtitle;
  final bool isMultiLine;
  final TextStyle? valueTextStyle;
  final Widget? valueWidget;
  const _StatCard({
    required this.title,
    this.value = '',
    this.subtitle,
    this.isMultiLine = false,
    this.valueTextStyle,
    this.valueWidget,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 8,
      shadowColor: Colors.black26,
      color: const Color(0xFFECEDEF),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: const TextStyle(fontSize: 17, color: Colors.black, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            if (valueWidget != null)
              valueWidget!
            else if (isMultiLine)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: value.split('\n').map((line) => Text(line, style: valueTextStyle ?? const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black))).toList(),
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(
                    child: Text(
                      value,
                      style: valueTextStyle ?? const TextStyle(fontSize: 38, fontWeight: FontWeight.bold, color: Colors.black),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(width: 4),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(subtitle!, style: const TextStyle(fontSize: 17, color: Colors.black)),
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
      elevation: 8,
      shadowColor: Colors.black26,
      color: const Color(0xFFECEDEF),
      margin: const EdgeInsets.only(bottom: 8, top: 0, left: 0, right: 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title.isNotEmpty) ...[
              Text(title, style: const TextStyle(fontSize: 17, color: Colors.black, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
            ],
            DefaultTextStyle(
              style: const TextStyle(color: Colors.black),
              child: child,
            ),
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