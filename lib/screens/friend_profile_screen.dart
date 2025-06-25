import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/friend_models.dart';
import '../models/languages.dart';
import '../services/user_service.dart';
import '../services/friend_service.dart';
import 'list_details_screen.dart';
import 'dart:async';

class FriendProfileScreen extends StatefulWidget {
  final String friendId;
  final String friendName;
  final String friendUsername;
  final String? friendProfileImageUrl;
  final String? friendNativeLanguage;
  final String? friendLearningLanguage;

  const FriendProfileScreen({
    super.key,
    required this.friendId,
    required this.friendName,
    required this.friendUsername,
    this.friendProfileImageUrl,
    this.friendNativeLanguage,
    this.friendLearningLanguage,
  });

  @override
  State<FriendProfileScreen> createState() => _FriendProfileScreenState();
}

class _FriendProfileScreenState extends State<FriendProfileScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  UserProfile? _friendProfile;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadFriendProfile();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() {
    // The StreamBuilder automatically handles live updates. This function is primarily
    // to provide the user with the visual feedback of the pull-to-refresh action.
    final completer = Completer<void>();
    Future.delayed(const Duration(seconds: 1), () {
      completer.complete();
    });
    return completer.future;
  }

  Future<void> _loadFriendProfile() async {
    try {
      final profile = await FriendService.getUserProfile(widget.friendId);
      setState(() {
        _friendProfile = profile;
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading friend profile: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.friendName),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) async {
              if (value == 'remove') {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Remove Friend'),
                    content: Text('Are you sure you want to remove ${widget.friendName} from your friends?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: TextButton.styleFrom(foregroundColor: Colors.red),
                        child: const Text('Remove'),
                      ),
                    ],
                  ),
                );
                
                if (confirmed == true) {
                  final success = await FriendService.removeFriend(widget.friendId);
                  if (!mounted) return;
                  final messenger = ScaffoldMessenger.of(context);
                  if (success) {
                    Navigator.of(context).pop();
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text('Removed ${widget.friendName} from friends'),
                        backgroundColor: Colors.orange,
                      ),
                    );
                  } else {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('Failed to remove friend'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'remove',
                child: Row(
                  children: [
                    Icon(Icons.person_remove, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Remove Friend'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Profile Picture and Username Section
                Container(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    children: [
                      // Profile Picture
                      CircleAvatar(
                        radius: 60,
                        backgroundColor: Colors.grey[300],
                        backgroundImage: widget.friendProfileImageUrl != null && widget.friendProfileImageUrl!.startsWith('http') 
                            ? NetworkImage(widget.friendProfileImageUrl!) as ImageProvider
                            : null,
                        child: widget.friendProfileImageUrl == null
                            ? Text(
                                widget.friendName.isNotEmpty 
                                    ? widget.friendName[0].toUpperCase() 
                                    : '?',
                                style: const TextStyle(
                                  fontSize: 40,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(height: 16),
                      // Username
                      Text(
                        '@${widget.friendUsername}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey,
                        ),
                      ),
                      if (widget.friendNativeLanguage != null || widget.friendLearningLanguage != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            '${widget.friendNativeLanguage ?? 'Unknown'} → ${widget.friendLearningLanguage ?? 'Unknown'}',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                // Tabs
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.2),
                        spreadRadius: 1,
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: TabBar(
                    controller: _tabController,
                    labelColor: Colors.blue,
                    unselectedLabelColor: Colors.grey,
                    indicatorColor: Colors.blue,
                    tabs: const [
                      Tab(child: Text('Stats', style: TextStyle(fontSize: 14))),
                      Tab(child: Text('Lists', style: TextStyle(fontSize: 14))),
                    ],
                  ),
                ),
                // Tab Content
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildStatsTab(),
                      _buildListsTab(),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildStatsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Learning Statistics',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  StreamBuilder<DocumentSnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .doc(widget.friendId)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Text('Error loading stats');
                      }
                      
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      
                      final userData = snapshot.data?.data() as Map<String, dynamic>?;
                      final activityDates = List<String>.from(userData?['activityDates'] ?? []);
                      
                      return Column(
                        children: [
                          FutureBuilder<int>(
                            future: UserService.getUserStreak(widget.friendId),
                            builder: (context, streakSnapshot) {
                              if (streakSnapshot.connectionState == ConnectionState.waiting) {
                                return _buildStatRow('Current Streak', 'Loading...');
                              }
                              final streak = streakSnapshot.data ?? 0;
                              return _buildStatRow('Current Streak', '$streak days');
                            },
                          ),
                          _buildStatRow('Total Active Days', '${activityDates.length}'),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Vocabulary Lists',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .doc(widget.friendId)
                        .collection('vocabLists')
                        .where('privacy', whereIn: ['public', 'friends'])
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        print('[DEBUG] StreamBuilder error: \\${snapshot.error}');
                        return const Text('Error loading lists');
                      }
                      
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      
                      final lists = snapshot.data?.docs ?? [];
                      int totalWords = 0;
                      int totalReviews = 0;
                      
                      // Debugging: print out all fetched lists
                      for (final list in lists) {
                        final data = list.data() as Map<String, dynamic>;
                        print('[DEBUG] Friend list loaded: id=${list.id}, title=${data['title']}, privacy=${data['privacy']}');
                      }
                      
                      return Column(
                        children: [
                          _buildStatRow('Lists Created', '${lists.length}'),
                          FutureBuilder<List<int>>(
                            future: _getTotalWordsAndReviews(lists),
                            builder: (context, wordsSnapshot) {
                              if (wordsSnapshot.connectionState == ConnectionState.waiting) {
                                return const Center(child: CircularProgressIndicator());
                              }
                              
                              final wordsData = wordsSnapshot.data ?? [0, 0];
                              totalWords = wordsData[0];
                              totalReviews = wordsData[1];
                              
                              return Column(
                                children: [
                                  _buildStatRow('Total Words', '$totalWords'),
                                  _buildStatRow('Total Reviews', '$totalReviews'),
                                ],
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListsTab() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(widget.friendId)
          .collection('vocabLists')
          .where('privacy', whereIn: ['public', 'friends'])
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          print('[DEBUG] StreamBuilder error: \\${snapshot.error}');
          return RefreshIndicator(
            onRefresh: _handleRefresh,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.5,
                child: Center(
                  child: Text('Error loading lists. Pull to refresh.\n\n\\${snapshot.error}'),
                ),
              ),
            ),
          );
        }
        
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        
        final lists = snapshot.data?.docs ?? [];
        // Debugging: print out all fetched lists
        for (final list in lists) {
          final data = list.data() as Map<String, dynamic>;
          print('[DEBUG] Friend list loaded: id=${list.id}, title=${data['title']}, privacy=${data['privacy']}');
        }
        
        return RefreshIndicator(
          onRefresh: _handleRefresh,
          child: lists.isEmpty
              ? Stack(
                  children: [
                    ListView(), // Ensures the pull-to-refresh is always available
                    const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.lock, size: 64, color: Colors.grey),
                          SizedBox(height: 16),
                          Text(
                            'No public lists available',
                            style: TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'This friend hasn\'t made any lists public yet',
                            style: TextStyle(fontSize: 14, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16.0),
                  itemCount: lists.length,
                  itemBuilder: (context, index) {
                    try {
                      final list = lists[index];
                      final data = list.data();
                      if (data is! Map<String, dynamic>) {
                        print('[DEBUG] Skipping non-map document at index $index, id=${list.id}');
                        return ListTile(
                          title: Text('Invalid list data'),
                          subtitle: Text('Document is not a map'),
                        );
                      }
                      final title = data['title'] ?? 'Unknown List';
                      final language = data['language'] ?? 'Unknown';
                      final privacy = data['privacy'] ?? 'private';
                      final lastAccessed = data['lastAccessed'] is Timestamp ? data['lastAccessed'] as Timestamp : null;
                      final flag = _languageFlag(language);
                      
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.blue,
                            child: Text(
                              flag,
                              style: const TextStyle(fontSize: 18),
                            ),
                          ),
                          title: Text(title),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(language),
                              Row(
                                children: [
                                  Icon(
                                    privacy == 'public' ? Icons.public : (privacy == 'friends' ? Icons.people : Icons.lock),
                                    size: 14,
                                    color: Colors.grey,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    privacy == 'public'
                                        ? 'Public'
                                        : (privacy == 'friends' ? 'Friends Only' : 'Private'),
                                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                                  ),
                                  if (lastAccessed != null) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      '• ${_formatTimeAgo(lastAccessed.toDate())}',
                                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => ListDetailsScreen(
                                  listId: list.id,
                                  listTitle: title,
                                  userId: widget.friendId,
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    } catch (e, stack) {
                      print('[DEBUG] Error rendering list at index $index: $e');
                      print(stack);
                      return ListTile(
                        title: Text('Error loading this list'),
                        subtitle: Text(e.toString()),
                      );
                    }
                  },
                ),
        );
      },
    );
  }

  Future<List<int>> _getTotalWordsAndReviews(List<QueryDocumentSnapshot> lists) async {
    int totalWords = 0;
    int totalReviews = 0;
    
    for (final list in lists) {
      try {
        // Get word count from list document data instead of accessing words subcollection
        final listData = list.data() as Map<String, dynamic>;
        final wordCount = listData['wordCount'] ?? 0;
        totalWords += wordCount as int;
        
        // Get total reviews from list data
        totalReviews += (listData['totalReviews'] ?? 0) as int;
      } catch (e) {
        print('Error getting data for list ${list.id}: $e');
        // If we can't get the data, skip this list
        continue;
      }
    }
    
    return [totalWords, totalReviews];
  }

  Widget _buildStatRow(String label, String value) {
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
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.blue,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 0) {
      return '${difference.inDays} day${difference.inDays == 1 ? '' : 's'} ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} hour${difference.inHours == 1 ? '' : 's'} ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} minute${difference.inMinutes == 1 ? '' : 's'} ago';
    } else {
      return 'Just now';
    }
  }

  String _languageFlag(String language) {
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
} 