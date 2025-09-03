import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../models/languages.dart';
import '../services/friend_service.dart';
import '../models/friend_models.dart';
import 'friend_search_screen.dart';
import 'friend_requests_screen.dart';
import '../services/user_service.dart';
import 'friend_profile_screen.dart';
import 'auth_screen.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'dart:ui';

class ProfileScreen extends StatefulWidget {
  final String? initialTab;
  const ProfileScreen({super.key, this.initialTab});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with SingleTickerProviderStateMixin {
  bool _isLoading = false;
  bool _showVerbOption = false;
  String? _selectedNativeLanguage;
  String _loadedName = '';
  String? _loadedNativeLanguage;
  String _defaultPrivacy = 'Private';
  String? _profileImageUrl;
  bool _isUploadingImage = false;
  String? _username;
  late TabController _tabController;
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    // Set initial tab if provided
    if (widget.initialTab == 'requests') {
      _tabController.index = 2;
    } else if (widget.initialTab == 'friends') {
      _tabController.index = 1;
    } else {
      _tabController.index = 0;
    }
    _loadUserData();
    _initLocalNotifications();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    if (userDoc.exists) {
      final data = userDoc.data() as Map<String, dynamic>;
      setState(() {
        _selectedNativeLanguage = data['nativeLanguage'];
        _showVerbOption = data['showVerbOption'] ?? false;
        _defaultPrivacy = (data['defaultPrivacy'] ?? 'Private').toString().capitalize();
        _loadedName = data['name'] ?? '';
        _loadedNativeLanguage = data['nativeLanguage'];
        _profileImageUrl = data['profileImageUrl'];
        _username = data['username'];
      });
    }
  }

  Future<void> _pickImage() async {
    try {
      final ImagePicker picker = ImagePicker();
      
      // Show a dialog to choose between camera and gallery
      final ImageSource? source = await showDialog<ImageSource>(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('Choose Image Source'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_library),
                  title: const Text('Photo Library'),
                  onTap: () => Navigator.of(context).pop(ImageSource.gallery),
                ),
                ListTile(
                  leading: const Icon(Icons.camera_alt),
                  title: const Text('Camera'),
                  onTap: () => Navigator.of(context).pop(ImageSource.camera),
                ),
              ],
            ),
          );
        },
      );

      if (source == null) return; // User cancelled

      print('Picking image from: $source'); // Debug print
      
      final XFile? image = await picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );

      if (image != null) {
        print('Image selected: ${image.path}'); // Debug print
        
        setState(() {
          _isUploadingImage = true;
        });

        try {
          final user = FirebaseAuth.instance.currentUser;
          if (user == null) {
            throw Exception('User not authenticated');
          }

          // If there's an old image URL in Firebase Storage, delete it.
          if (_profileImageUrl != null && _profileImageUrl!.startsWith('http')) {
            try {
              await FirebaseStorage.instance.refFromURL(_profileImageUrl!).delete();
            } on FirebaseException catch (e) {
              if (e.code == 'object-not-found') {
                // This is fine, the object didn't exist anyway.
                print('Old profile picture not found, continuing with upload.');
              } else {
                // A different Firebase error occurred, rethrow it to be handled.
                rethrow;
              }
            }
          }

          // Upload image to Firebase Storage
          final storageRef = FirebaseStorage.instance
              .ref()
              .child('profile_images')
              .child('${user.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg');

          final file = File(image.path);
          final uploadTask = storageRef.putFile(file);
          
          // Wait for upload to complete
          final snapshot = await uploadTask;
          
          // Get the download URL
          final downloadUrl = await snapshot.ref.getDownloadURL();
          
          // Update Firestore with the download URL
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .update({
            'profileImageUrl': downloadUrl,
          });

          setState(() {
            _profileImageUrl = downloadUrl;
            _isUploadingImage = false;
          });

          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profile picture updated successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        } catch (e) {
          print('Error updating profile picture: $e'); // Debug print
          setState(() {
            _isUploadingImage = false;
          });
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error updating profile picture: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } else {
        print('No image selected'); // Debug print
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No image selected'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      print('Error in image picker: $e'); // Debug print
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error accessing image picker: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const SettingsPage()),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Profile Picture and Username Section
          Container(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              children: [
                // Profile Picture
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 60,
                      backgroundColor: Colors.grey[300],
                      backgroundImage: _profileImageUrl != null && _profileImageUrl!.startsWith('http') 
                          ? NetworkImage(_profileImageUrl!) as ImageProvider
                          : null,
                      child: _profileImageUrl == null
                          ? Text(
                              _loadedName.isNotEmpty 
                                  ? _loadedName[0].toUpperCase() 
                                  : '?',
                              style: const TextStyle(
                                fontSize: 40,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey,
                              ),
                            )
                          : null,
                    ),
                    if (_isUploadingImage)
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.5),
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                        child: IconButton(
                          icon: const Icon(
                            Icons.camera_alt,
                            color: Colors.white,
                            size: 20,
                          ),
                          onPressed: _isUploadingImage ? null : _pickImage,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Username
                if (_username != null)
                  Text(
                    '@$_username',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey,
                    ),
                  ),
                // Remove Push Notifications switch and Test notification button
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
            child: StreamBuilder<int>(
              stream: FriendService.getPendingRequestCount(),
              builder: (context, snapshot) {
                final pendingCount = snapshot.data ?? 0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 0),
                  child: TabBar(
                    controller: _tabController,
                    labelColor: Colors.blue,
                    unselectedLabelColor: Colors.grey,
                    indicatorColor: Colors.blue,
                    tabs: [
                      const Tab(child: Text('Stats', style: TextStyle(fontSize: 14))),
                      const Tab(child: Text('Friends', style: TextStyle(fontSize: 14))),
                      Tab(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Requests', style: TextStyle(fontSize: 14)),
                            if (pendingCount > 0) ...[
                              const SizedBox(width: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: Colors.red,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$pendingCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          // Tab Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildStatsTab(),
                _buildFriendsTab(),
                _buildFriendRequestsTab(),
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
                        .doc(FirebaseAuth.instance.currentUser?.uid)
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
                            future: UserService.getUserStreak(FirebaseAuth.instance.currentUser?.uid),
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
                        .doc(FirebaseAuth.instance.currentUser?.uid)
                        .collection('vocabLists')
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Text('Error loading lists');
                      }
                      
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      
                      final lists = snapshot.data?.docs ?? [];
                      int totalWords = 0;
                      int totalReviews = 0;
                      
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
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Recent Activity',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .doc(FirebaseAuth.instance.currentUser?.uid)
                        .collection('vocabLists')
                        .orderBy('lastAccessed', descending: true)
                        .limit(5)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Text('Error loading activity');
                      }
                      
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      
                      final lists = snapshot.data?.docs ?? [];
                      
                      if (lists.isEmpty) {
                        return const Center(
                          child: Column(
                            children: [
                              Icon(Icons.timeline, size: 64, color: Colors.grey),
                              SizedBox(height: 16),
                              Text(
                                'No recent activity',
                                style: TextStyle(fontSize: 16, color: Colors.grey),
                              ),
                            ],
                          ),
                        );
                      }
                      
                      return Column(
                        children: lists.map((list) {
                          final data = list.data() as Map<String, dynamic>;
                          final title = data['title'] ?? 'Unknown List';
                          final language = data['language'] ?? 'Unknown';
                          final lastAccessed = data['lastAccessed'] as Timestamp?;
                          
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4.0),
                            child: Row(
                              children: [
                                Icon(Icons.list, color: Colors.blue, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        style: const TextStyle(fontWeight: FontWeight.w500),
                                      ),
                                      Text(
                                        language,
                                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                                if (lastAccessed != null)
                                  Text(
                                    _formatTimeAgo(lastAccessed.toDate()),
                                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                                  ),
                              ],
                            ),
                          );
                        }).toList(),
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

  Future<List<int>> _getTotalWordsAndReviews(List<QueryDocumentSnapshot> lists) async {
    int totalWords = 0;
    int totalReviews = 0;
    
    for (final list in lists) {
      try {
        // Get words count
        final wordsSnapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(FirebaseAuth.instance.currentUser?.uid)
            .collection('vocabLists')
            .doc(list.id)
            .collection('words')
            .get();
        
        totalWords += wordsSnapshot.docs.length;
        
        // Get total reviews from list data
        final listData = list.data() as Map<String, dynamic>;
        totalReviews += (listData['totalReviews'] ?? 0) as int;
      } catch (e) {
        print('Error getting words for list ${list.id}: $e');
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

  Widget _buildFriendsTab() {
    return Column(
      children: [
        // Friends Header
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Friends',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.add),
                    tooltip: 'Add Friend',
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (context) => const FriendSearchScreen()),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        // Friends List
        Expanded(
          child: StreamBuilder<List<Friend>>(
            stream: FriendService.getFriends(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(child: Text('Error loading friends'));
              }
              
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              
              final friends = snapshot.data ?? [];
              
              if (friends.isEmpty) {
                return const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.people_outline, size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text(
                        'No friends yet',
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Search for friends to get started!',
                        style: TextStyle(fontSize: 14, color: Colors.grey),
                      ),
                    ],
                  ),
                );
              }
              
              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                itemCount: friends.length,
                itemBuilder: (context, index) {
                  final friend = friends[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.blue,
                        backgroundImage: friend.profileImageUrl != null && friend.profileImageUrl!.startsWith('http')
                            ? NetworkImage(friend.profileImageUrl!)
                            : null,
                        child: friend.profileImageUrl == null || !friend.profileImageUrl!.startsWith('http')
                            ? Text(
                                friend.name.isNotEmpty ? friend.name[0].toUpperCase() : '?',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              )
                            : null,
                      ),
                      title: Text(friend.name),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('@${friend.username}'),
                          if (friend.nativeLanguage != null || friend.learningLanguage != null)
                            Text(
                              '${friend.nativeLanguage ?? 'Unknown'} → ${friend.learningLanguage ?? 'Unknown'}',
                              style: const TextStyle(fontSize: 12),
                            ),
                        ],
                      ),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => FriendProfileScreen(
                              friendId: friend.friendId,
                              friendName: friend.name,
                              friendUsername: friend.username,
                              friendProfileImageUrl: friend.profileImageUrl,
                              friendNativeLanguage: friend.nativeLanguage,
                              friendLearningLanguage: friend.learningLanguage,
                            ),
                          ),
                        );
                      },
                      trailing: PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert),
                        onSelected: (value) async {
                          if (value == 'remove') {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('Remove Friend'),
                                content: Text('Are you sure you want to remove ${friend.name} from your friends?'),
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
                              // Get the messenger before the async operation
                              final messenger = ScaffoldMessenger.of(context);
                              final success = await FriendService.removeFriend(friend.friendId);
                              if (!mounted) return;
                              
                              if (success) {
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text('Removed ${friend.name} from friends'),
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
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFriendRequestsTab() {
    return StreamBuilder<List<FriendRequest>>(
      stream: FriendService.getIncomingRequests(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final requests = snapshot.data ?? [];

        if (requests.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inbox, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text(
                  'No incoming friend requests',
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16.0),
          itemCount: requests.length,
          itemBuilder: (context, index) {
            final request = requests[index];
            return Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 0),
                child: ListTile(
                  leading: FutureBuilder<DocumentSnapshot>(
                    future: FirebaseFirestore.instance.collection('users').doc(request.fromUserId).get(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const CircleAvatar(
                          backgroundColor: Colors.blue,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        );
                      }
                      final data = snapshot.data?.data() as Map<String, dynamic>?;
                      final profileImageUrl = data?['profileImageUrl'] as String?;
                      return _buildProfileAvatar(
                        profileImageUrl,
                        request.fromName.isNotEmpty ? request.fromName[0].toUpperCase() : '?',
                      );
                    },
                  ),
                  title: Text(request.fromName),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('@${request.fromUsername}'),
                      Text(
                        'Sent ${_formatTimeAgo(request.createdAt)}',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.check_circle, color: Colors.green, size: 34), // Increased size
                        tooltip: 'Accept',
                        onPressed: () => _acceptRequest(request),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                      IconButton(
                        icon: const Icon(Icons.cancel, color: Colors.red, size: 34), // Increased size
                        tooltip: 'Decline',
                        onPressed: () => _declineRequest(request),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _acceptRequest(FriendRequest request) async {
    final success = await FriendService.acceptFriendRequest(request.id);
    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('You are now friends with ${request.fromName}!'),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to accept friend request. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _declineRequest(FriendRequest request) async {
    final success = await FriendService.declineFriendRequest(request.id);
    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Declined friend request from ${request.fromName}'),
          backgroundColor: Colors.orange,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to decline friend request. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
    }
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

  Widget _buildProfileAvatar(String? imageUrl, String fallbackLetter) {
    if (imageUrl == null || imageUrl.isEmpty) {
      return CircleAvatar(
        backgroundColor: Colors.blue,
        child: Text(
          fallbackLetter,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      );
    } else if (imageUrl.startsWith('http')) {
      return CircleAvatar(
        backgroundColor: Colors.blue,
        backgroundImage: NetworkImage(imageUrl),
      );
    } else if (imageUrl.startsWith('/')) {
      return CircleAvatar(
        backgroundColor: Colors.blue,
        backgroundImage: FileImage(File(imageUrl)),
      );
    } else {
      return CircleAvatar(
        backgroundColor: Colors.blue,
        child: Text(
          fallbackLetter,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      );
    }
  }

  Future<void> _initLocalNotifications() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    final DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings();
    final InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );
    await flutterLocalNotificationsPlugin.initialize(initializationSettings);
  }

  Future<void> _showTestNotification() async {
    print('Attempting to show local notification');
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails('test_channel', 'Test Channel',
            channelDescription: 'Channel for test notifications',
            importance: Importance.max,
            priority: Priority.high,
            showWhen: false);
    const DarwinNotificationDetails iosPlatformChannelSpecifics =
        DarwinNotificationDetails();
    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iosPlatformChannelSpecifics,
    );
    await flutterLocalNotificationsPlugin.show(
      0,
      'Test Notification',
      'This is a test notification from the app!',
      platformChannelSpecifics,
    );
  }
}

// SettingsPage to be implemented
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _showVerbOption = false;
  String _defaultPrivacy = 'Private';
  bool _isLoading = false;
  final _nameController = TextEditingController();
  String? _selectedNativeLanguage;
  String? _selectedLearningLanguage;
  String _loadedName = '';
  String _loadedUsername = '';
  bool _notificationsEnabled = true;
  bool _dailyReminderEnabled = false;
  TimeOfDay _dailyReminderTime = const TimeOfDay(hour: 8, minute: 0);

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _loadNotificationSetting();
    _loadDailyReminderSetting();
  }

  Future<void> _loadSettings() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    if (userDoc.exists) {
      final data = userDoc.data() as Map<String, dynamic>;
      setState(() {
        _showVerbOption = data['showVerbOption'] ?? false;
        _defaultPrivacy = (data['defaultPrivacy'] ?? 'Private').toString().capitalize();
        _nameController.text = data['name'] ?? '';
        _selectedNativeLanguage = data['nativeLanguage'];
        _selectedLearningLanguage = data['learningLanguage'];
        _loadedName = data['name'] ?? '';
        _loadedUsername = data['username'] ?? '';
      });
    }
  }

  Future<void> _loadNotificationSetting() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    if (userDoc.exists) {
      final data = userDoc.data() as Map<String, dynamic>;
      setState(() {
        _notificationsEnabled = data['notificationsEnabled'] ?? true;
      });
    }
  }

  Future<void> _loadDailyReminderSetting() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    if (userDoc.exists) {
      final data = userDoc.data() as Map<String, dynamic>;
      setState(() {
        _dailyReminderEnabled = data['dailyReminderEnabled'] ?? false;
        final timeString = data['dailyReminderTime'] as String?;
        if (timeString != null && timeString.contains(':')) {
          _dailyReminderTime = utcStringToLocalTimeOfDay(timeString);
        }
      });
    }
  }

  Future<void> _setNotificationsEnabled(bool value) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() {
      _notificationsEnabled = value;
    });
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .update({'notificationsEnabled': value});
  }

  Future<void> _setDailyReminderEnabled(bool value) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() {
      _dailyReminderEnabled = value;
    });
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .update({'dailyReminderEnabled': value});
  }

  Future<void> _setDailyReminderTime(TimeOfDay time) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() {
      _dailyReminderTime = time;
    });
    final utcTimeString = timeOfDayToUtcString(time);
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .update({'dailyReminderTime': utcTimeString});
  }

  // Helper to update a single field
  Future<void> _updateUserField(String field, dynamic value) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({field: value});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved $field'), duration: const Duration(milliseconds: 800)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving $field: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _logout() async {
    try {
      await FirebaseAuth.instance.signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const AuthScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error logging out: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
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
                    const Text('Profile Settings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    Focus(
                      onFocusChange: (hasFocus) {
                        if (!hasFocus) {
                          _updateUserField('name', _nameController.text.trim());
                        }
                      },
                      child: TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Name',
                          border: OutlineInputBorder(),
                        ),
                        onFieldSubmitted: (_) => _updateUserField('name', _nameController.text.trim()),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter your name';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: _selectedNativeLanguage,
                      decoration: const InputDecoration(
                        labelText: 'Native Language',
                        border: OutlineInputBorder(),
                      ),
                      items: supportedLanguages.keys.map((language) {
                        return DropdownMenuItem(
                          value: language,
                          child: Text(language),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedNativeLanguage = value;
                        });
                        _updateUserField('nativeLanguage', value);
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: _selectedLearningLanguage,
                      decoration: const InputDecoration(
                        labelText: 'Learning Language',
                        border: OutlineInputBorder(),
                      ),
                      items: supportedLanguages.keys.map((language) {
                        return DropdownMenuItem(
                          value: language,
                          child: Text(language),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedLearningLanguage = value;
                        });
                        _updateUserField('learningLanguage', value);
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
                    const Text('Preferences', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      title: const Text('Show Verb Option'),
                      subtitle: const Text('Display verb tense options when adding words'),
                      value: _showVerbOption,
                      onChanged: (value) async {
                        setState(() => _showVerbOption = value);
                        _updateUserField('showVerbOption', value);
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Notification Settings Section
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Notification Settings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    // Push Notifications toggle (SwitchListTile for consistency)
                    SwitchListTile(
                      title: const Text('Push Notifications'),
                      value: _notificationsEnabled,
                      onChanged: (value) => _setNotificationsEnabled(value),
                      activeColor: Colors.blue,
                      contentPadding: EdgeInsets.zero,
                    ),
                    const Divider(height: 32),
                    // Daily Practice Reminder toggle and time selector
                    SwitchListTile(
                      title: const Text('Daily Practice Reminder'),
                      subtitle: Text(_dailyReminderEnabled
                          ? 'Reminder set for ${_dailyReminderTime.format(context)}'
                          : 'No daily reminder set'),
                      value: _dailyReminderEnabled,
                      onChanged: (value) => _setDailyReminderEnabled(value),
                      activeColor: Colors.blue,
                      contentPadding: EdgeInsets.zero,
                    ),
                    if (_dailyReminderEnabled)
                      Padding(
                        padding: const EdgeInsets.only(left: 16.0, top: 8.0),
                        child: Row(
                          children: [
                            const Icon(Icons.access_time, color: Colors.blue),
                            const SizedBox(width: 8),
                            Text('Reminder Time: ${_dailyReminderTime.format(context)}'),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              onPressed: () async {
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: _dailyReminderTime,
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
                                  _setDailyReminderTime(adjustedTime);
                                }
                              },
                              child: const Text('Change'),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    const Text(
                      'You will receive a notification like:\n"Time to practise today! Keep your streak going!"\n\nNote: Reminder times are set in 10-minute intervals.',
                      style: TextStyle(fontSize: 13, color: Colors.grey),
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
                    const Text('Default List Privacy', style: TextStyle(fontSize: 16)),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: _defaultPrivacy,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Private', child: Text('Private')),
                        DropdownMenuItem(value: 'Public', child: Text('Public')),
                        DropdownMenuItem(value: 'Friends', child: Text('Friends Only')),
                      ],
                      onChanged: (val) async {
                        setState(() => _defaultPrivacy = val ?? 'Private');
                        _updateUserField('defaultPrivacy', val ?? 'Private');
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
                    const Text('Account', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _logout,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Logout'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            // App version at the bottom
            Center(
              child: Text(
                'Version 1.2.3',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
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
}

extension StringExtension on String {
  String capitalize() {
    return "${this[0].toUpperCase()}${substring(1).toLowerCase()}";
  }
} 