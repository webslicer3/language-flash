import 'package:flutter/material.dart';
import 'dart:io';
import '../services/friend_service.dart';
import '../models/friend_models.dart';

class FriendSearchScreen extends StatefulWidget {
  const FriendSearchScreen({super.key});

  @override
  State<FriendSearchScreen> createState() => _FriendSearchScreenState();
}

class _FriendSearchScreenState extends State<FriendSearchScreen> {
  final _searchController = TextEditingController();
  List<UserProfile> _searchResults = [];
  bool _isSearching = false;
  bool _hasSearched = false;
  List<FriendRequest> _outgoingRequests = [];

  @override
  void initState() {
    super.initState();
    FriendService.getOutgoingRequests().listen((requests) {
      setState(() {
        _outgoingRequests = requests;
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _searchUsers() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _hasSearched = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
    });

    try {
      final results = await FriendService.searchUsers(query);
      setState(() {
        _searchResults = results;
        _hasSearched = true;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error searching users: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
      }
    }
  }

  Future<void> _sendFriendRequest(String username) async {
    final success = await FriendService.sendFriendRequest(username);
    if (!mounted) return;
    if (success) {
      // Optimistically add a pending request
      setState(() {
        final user = _searchResults.firstWhere((u) => u.username == username);
        _outgoingRequests.add(FriendRequest(
          id: '', // Temporary, will be replaced by stream
          fromUserId: '',
          fromUsername: '',
          fromName: '',
          fromProfileImageUrl: null,
          toUserId: user.userId,
          toUsername: user.username,
          toName: user.name,
          status: 'pending',
          createdAt: DateTime.now(),
        ));
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Friend request sent to @$username'),
          backgroundColor: Colors.green,
        ),
      );
      await _searchUsers();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to send friend request. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _cancelFriendRequest(String userId) async {
    FriendRequest? request;
    try {
      request = _outgoingRequests.firstWhere(
        (r) => r.toUserId == userId && r.status == 'pending',
      );
    } catch (e) {
      request = null;
    }
    if (request != null) {
      final success = await FriendService.cancelFriendRequest(request.id);
      if (!mounted) return;
      if (success) {
        // Optimistically remove the pending request
        setState(() {
          _outgoingRequests.removeWhere((r) => r.toUserId == userId && r.status == 'pending');
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Friend request cancelled'),
            backgroundColor: Colors.orange,
          ),
        );
        await _searchUsers();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to cancel friend request.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  bool _isRequestPending(String userId) {
    return _outgoingRequests.any((r) => r.toUserId == userId && r.status == 'pending');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Find Friends'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Search by username',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        decoration: const InputDecoration(
                          hintText: 'Enter username...',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _searchUsers(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _isSearching ? null : _searchUsers,
                      child: _isSearching
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Search'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _buildSearchResults(),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults() {
    if (!_hasSearched) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search,
              size: 64,
              color: Colors.grey,
            ),
            SizedBox(height: 16),
            Text(
              'Search for users by their username',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      );
    }

    if (_searchResults.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.person_off,
              size: 64,
              color: Colors.grey,
            ),
            SizedBox(height: 16),
            Text(
              'No users found',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final user = _searchResults[index];
        final isPending = _isRequestPending(user.userId);
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.blue,
              backgroundImage: user.profileImageUrl != null 
                  ? FileImage(File(user.profileImageUrl!)) 
                  : null,
              child: user.profileImageUrl == null
                  ? Text(
                      user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
            title: Text(user.name),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('@${user.username}'),
                if (user.nativeLanguage != null || user.learningLanguage != null)
                  Text(
                    '${user.nativeLanguage ?? 'Unknown'} → ${user.learningLanguage ?? 'Unknown'}',
                    style: const TextStyle(fontSize: 12),
                  ),
              ],
            ),
            trailing: isPending
                ? ElevatedButton(
                    onPressed: () => _cancelFriendRequest(user.userId),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey.shade300,
                      foregroundColor: Colors.black54,
                      elevation: 0,
                    ),
                    child: const Text('Cancel'),
                  )
                : ElevatedButton(
                    onPressed: () => _sendFriendRequest(user.username),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Add Friend'),
                  ),
          ),
        );
      },
    );
  }
} 