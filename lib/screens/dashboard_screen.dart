import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'list_details_screen.dart';
import 'home_screen.dart';
import '../widgets/friend_activity_widget.dart';
import 'package:languageflash/services/user_service.dart';
import 'profile_completion_screen.dart';
import 'profile_screen.dart';
import 'dart:ui';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import '../services/smart_review_service.dart';
import 'flashcard_details_screen.dart';
import 'package:flutter/services.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  _DashboardScreenState createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    _checkProfileAndRedirect();
    _checkReminderPrompt();
  }

  Future<void> _checkProfileAndRedirect() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    
    try {
      // Wait a bit to ensure Firestore doc is created
      await Future.delayed(const Duration(milliseconds: 500));
      
      final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      
      // If document doesn't exist, user needs to complete profile
      if (!doc.exists) {
        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => const ProfileCompletionScreen(),
            ),
          );
        }
        return;
      }
      
      final data = doc.data() as Map<String, dynamic>?;
      final username = data?['username'];
      
      // Check if username is missing or empty
      if (username == null || username.toString().trim().isEmpty) {
        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => const ProfileCompletionScreen(),
            ),
          );
        }
      }
    } catch (e) {
      print('Error checking profile completeness: $e');
      // If there's an error, assume profile is incomplete and redirect
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => const ProfileCompletionScreen(),
          ),
        );
      }
    }
  }

  Future<void> _refreshAll() async {
    setState(() {}); // Triggers FutureBuilders to reload
  }

  Future<void> _checkReminderPrompt() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      // Get user data to check if they have a reminder set
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!userDoc.exists) return;

      final data = userDoc.data() as Map<String, dynamic>;
      final hasReminderTime = data['dailyReminderTime'] != null;

      // If user already has a reminder set, don't show prompt
      if (hasReminderTime) return;

      // Check if we should show the prompt (every 3 days)
      final prefs = await SharedPreferences.getInstance();
      final lastPromptDate = prefs.getString('lastReminderPromptDate');
      final today = DateTime.now().toIso8601String().split('T')[0]; // YYYY-MM-DD format

      if (lastPromptDate != null) {
        final lastDate = DateTime.parse(lastPromptDate);
        final currentDate = DateTime.parse(today);
        final daysDifference = currentDate.difference(lastDate).inDays;

        // Only show prompt if it's been at least 3 days since last prompt
        if (daysDifference < 3) return;
      }

      // Show the reminder prompt
      if (mounted) {
        _showReminderPrompt();
      }

      // Update the last prompt date
      await prefs.setString('lastReminderPromptDate', today);
    } catch (e) {
      print('Error checking reminder prompt: $e');
    }
  }



    void _showReminderPrompt() {
    TimeOfDay selectedTime = const TimeOfDay(hour: 8, minute: 0);
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  const Icon(Icons.notifications_active, color: AppTheme.indigo, size: 28),
                  const SizedBox(width: 8),
                  const Text('Stay on Track!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Set a daily practice reminder to keep your learning streak going!',
                    style: TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.access_time, color: AppTheme.indigo, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Reminder time: ${selectedTime.format(context)}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: selectedTime,
                        builder: (context, child) {
                          return MediaQuery(
                            data: MediaQuery.of(context).copyWith(
                              alwaysUse24HourFormat: true,
                            ),
                            child: child!,
                          );
                        },
                      );
                      if (picked != null) {
                        // Round to nearest 10 minutes
                        final minute = (picked.minute / 10).round() * 10;
                        final adjustedTime = TimeOfDay(
                          hour: minute == 60 ? picked.hour + 1 : picked.hour,
                          minute: minute == 60 ? 0 : minute,
                        );
                        setState(() {
                          selectedTime = adjustedTime;
                        });
                      }
                    },
                    icon: const Icon(Icons.edit, size: 16),
                    label: const Text('Change Time'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey[200],
                      foregroundColor: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'You\'ll get a friendly nudge at your chosen time to practise your vocabulary.',
                    style: TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: const Text(
                    'Not now',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
                ElevatedButton(
                  onPressed: () async {
                    // Save the reminder settings
                    final user = FirebaseAuth.instance.currentUser;
                    if (user != null) {
                      try {
                        final utcTimeString = timeOfDayToUtcString(selectedTime);
                        await FirebaseFirestore.instance
                            .collection('users')
                            .doc(user.uid)
                            .update({
                          'dailyReminderEnabled': true,
                          'dailyReminderTime': utcTimeString,
                        });
                        
                        if (context.mounted) {
                          Navigator.of(context).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Daily reminder set for ${selectedTime.format(context)}!'),
                              backgroundColor: AppTheme.mint,
                            ),
                          );
                        }
                      } catch (e) {
                        print('Error setting reminder: $e');
                        if (context.mounted) {
                          Navigator.of(context).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Error setting reminder. Please try again.'),
                              backgroundColor: AppTheme.coral,
                            ),
                          );
                        }
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.indigo,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text('Set Reminder'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Words with FSRS memory stability of 3+ weeks.
  Future<int> _fetchWordsPractisedToday() async {
    try {
      return await SmartReviewService.masteredCount();
    } catch (e) {
      debugPrint('Error fetching mastered count: $e');
      return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        automaticallyImplyLeading: false,
        actions: [],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshAll,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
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
                        future: UserService.getUserStreak(user?.uid),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return _StatCard(
                              title: 'Streak',
                              value: '...',
                              subtitle: 'days',
                            );
                          }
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
                      child: FutureBuilder<int>(
                        future: _fetchWordsPractisedToday(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return _StatCard(
                              title: 'Learning Stats',
                              value: '...',
                              subtitle: 'words',
                            );
                          }
                          final wordsPractised = snapshot.data ?? 0;
                          return _StatCard(
                            title: 'Learning Stats',
                            valueWidget: RichText(
                              text: TextSpan(
                                style: const TextStyle(fontSize: 16, color: Colors.black),
                                children: [
                                  const TextSpan(text: 'You have mastered '),
                                  TextSpan(
                                    text: '$wordsPractised',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black),
                                  ),
                                  const TextSpan(text: ' words!'),
                                ],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const _SmartReviewCard(),
              const SizedBox(height: 16),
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
                          const Text('Your Recent Lists', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.black)),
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
                                color: AppTheme.indigo,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 100,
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
                                  height: 80,
                                  margin: const EdgeInsets.symmetric(vertical: 6),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceTint,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppTheme.indigoLight),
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
              // Suggested community lists full width
              _SectionCard(
                title: 'Suggested community lists',
                child: FutureBuilder<String?>(
                  future: _getUserLearningLanguage(),
                  builder: (context, languageSnapshot) {
                    if (!languageSnapshot.hasData || languageSnapshot.data == null) {
                      return const Text('Loading...', style: TextStyle(fontSize: 16, color: Colors.black54));
                    }
                    
                    final learningLanguage = languageSnapshot.data!;
                    
                    return StreamBuilder<QuerySnapshot>(
                      stream: _getSuggestedListsStream(learningLanguage),
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return Text('Error loading suggested lists: ${snapshot.error}', style: const TextStyle(fontSize: 16, color: AppTheme.coral));
                        }
                        
                        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                          return const Text('No suggested lists available for your learning language', style: TextStyle(fontSize: 16, color: Colors.black54));
                        }
                        
                        final docs = snapshot.data!.docs;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: docs.take(3).map((doc) {
                            final data = doc.data() as Map<String, dynamic>;
                            final title = data['title'] ?? 'Untitled';
                            final language = data['language'] ?? '';
                            final flag = _languageFlag(language);
                            
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8.0),
                              child: GestureDetector(
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => ListDetailsScreen(
                                        listId: doc.id,
                                        listTitle: title,
                                        userId: doc.reference.parent.parent?.id,
                                      ),
                                    ),
                                  );
                                },
                                child: _CommunityListRow(
                                  flag: flag,
                                  language: language,
                                  detail: title,
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              // Friends activity full width
              _SectionCard(
                title: '',
                child: FriendActivityWidget(),
              ),
            ],
          ),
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

  DateTime _stripTime(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  Future<int> _getStreak(String? uid) async {
    if (uid == null) return 0;
    try {
        final userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
        final data = userDoc.data();
        if (data == null || data['activityDates'] == null || data['activityDates'].isEmpty) {
            return 0;
        }

        final dateList = Set<String>.from(data['activityDates'])
            .map((d) => _stripTime(DateTime.parse(d)))
            .toList()
          ..sort();

        if (dateList.isEmpty) return 0;

        final today = _stripTime(DateTime.now());
        final yesterday = today.subtract(const Duration(days: 1));
        
        var lastPracticeDay = dateList.last;

        if (lastPracticeDay.isBefore(yesterday)) {
            return 0;
        }
        
        int streak = 1;
        
        for (int i = dateList.length - 2; i >= 0; i--) {
            DateTime currentDayInLoop = dateList[i];
            DateTime expectedPreviousDay = lastPracticeDay.subtract(const Duration(days: 1));

            if (currentDayInLoop == expectedPreviousDay) {
                streak++;
                lastPracticeDay = currentDayInLoop;
            } else {
                break;
            }
        }
        
        return streak;
    } catch (e) {
        print('Error calculating streak: $e');
        return 0;
    }
  }

  // Helper: Convert local TimeOfDay to UTC HH:mm string
  String timeOfDayToUtcString(TimeOfDay localTime) {
    final now = DateTime.now();
    final localDateTime = DateTime(now.year, now.month, now.day, localTime.hour, localTime.minute);
    final utcDateTime = localDateTime.toUtc();
    return utcDateTime.hour.toString().padLeft(2, '0') + ':' + utcDateTime.minute.toString().padLeft(2, '0');
  }

  // Helper: Convert UTC HH:mm string to local TimeOfDay
  TimeOfDay utcStringToLocalTimeOfDay(String utcString) {
    final now = DateTime.now();
    final parts = utcString.split(':');
    final utcDateTime = DateTime.utc(now.year, now.month, now.day, int.parse(parts[0]), int.parse(parts[1]));
    final localDateTime = utcDateTime.toLocal();
    return TimeOfDay(hour: localDateTime.hour, minute: localDateTime.minute);
  }

  // Helper: Get user's learning language
  Future<String?> _getUserLearningLanguage() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return null;
    }
    
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      
      if (userDoc.exists) {
        final data = userDoc.data() as Map<String, dynamic>;
        final learningLanguage = data['learningLanguage'] as String?;
        return learningLanguage;
      }
    } catch (e) {
      // Handle error silently
    }
    return null;
  }

  // Helper: Get stream of suggested lists for a specific language
  Stream<QuerySnapshot> _getSuggestedListsStream(String language) {
    try {
      final stream = FirebaseFirestore.instance
          .collectionGroup('vocabLists')
          .where('suggested_list', isEqualTo: true)
          .where('privacy', isEqualTo: 'public')
          .where('language', isEqualTo: language)
          .orderBy('createdAt', descending: true)
          .limit(5)
          .snapshots();
      
      return stream;
    } catch (e) {
      rethrow;
    }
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
    return _ElevatedSurface(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: const TextStyle(fontSize: 17, color: AppTheme.inkMuted, fontWeight: FontWeight.w600)),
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

/// White resting surface on the app's elevation scale (shadowSoft, r16).
/// Replaces the bordered [Card] so section cards lift off the tinted
/// scaffold instead of melting into it.
class _ElevatedSurface extends StatelessWidget {
  final Widget child;
  const _ElevatedSurface({required this.child});

  static final BorderRadius _radius = BorderRadius.circular(16);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: _radius,
          boxShadow: AppTheme.shadowSoft,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: _radius,
          clipBehavior: Clip.antiAlias,
          child: child,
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
    return _ElevatedSurface(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title.isNotEmpty) ...[
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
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

class _CommunityListRow extends StatelessWidget {
  final String flag;
  final String language;
  final String detail;
  const _CommunityListRow({required this.flag, required this.language, required this.detail});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceTint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.indigoLight),
      ),
      child: Row(
        children: [
          Text(flag, style: const TextStyle(fontSize: 26)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  language, 
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Colors.black87)
                ),
                const SizedBox(height: 2),
                Text(
                  detail, 
                  style: const TextStyle(fontSize: 14, color: Colors.black54),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
        ],
      ),
    );
  }
} 

/// Prominent entry point for the Daily Smart Review cross-list deck.
class _SmartReviewCard extends StatefulWidget {
  const _SmartReviewCard();

  @override
  State<_SmartReviewCard> createState() => _SmartReviewCardState();
}

class _SmartReviewCardState extends State<_SmartReviewCard> {
  bool _loading = false;
  late Future<int> _due = SmartReviewService.dueCount();

  Future<void> _open() async {
    if (_loading) return;
    HapticFeedback.lightImpact();
    setState(() => _loading = true);
    try {
      final deck = await SmartReviewService.buildDeck();
      if (!mounted) return;
      if (deck.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Nothing due right now. You're all caught up!")),
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FlashcardDetailsScreen(
            listId: '',
            listTitle: 'Due today',
            deck: deck,
          ),
        ),
      );
      if (mounted) {
        setState(() {
          _due = SmartReviewService.dueCount();
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Couldn't build your review deck: $e")),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          colors: [AppTheme.indigo, AppTheme.indigoDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: AppTheme.shadowLifted,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _open,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 14, 18),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Due today',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 2),
                      FutureBuilder<int>(
                        future: _due,
                        builder: (context, snap) {
                          final n = snap.data;
                          final text = n == null
                              ? 'Checking your schedule…'
                              : n == 0
                                  ? "All caught up. Nothing due"
                                  : '$n word${n == 1 ? '' : 's'} due · ${SmartReviewService.deckSize} per session';
                          return Text(
                            text,
                            style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.8)),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                AnimatedSwitcher(
                  duration: Motion.fast,
                  child: _loading
                      ? const SizedBox(
                          key: ValueKey('loading'),
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : const Icon(Icons.arrow_forward_rounded, key: ValueKey('arrow'), color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
