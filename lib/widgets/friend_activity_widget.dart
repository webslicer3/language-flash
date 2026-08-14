import 'package:flutter/material.dart';
import 'dart:io';
import '../services/friend_service.dart';
import '../models/friend_models.dart';
import '../screens/friend_profile_screen.dart';
import '../services/user_service.dart';
import '../theme/app_theme.dart';

class FriendActivityWidget extends StatelessWidget {
  const FriendActivityWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Friend>>(
      stream: FriendService.getFriends(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const SizedBox.shrink();
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final friends = snapshot.data ?? [];

        if (friends.isEmpty) {
          return const SizedBox.shrink();
        }

        // For now, show a simple list of friends
        // In the future, this could show actual activity like:
        // - Recent quiz completions
        // - New words learned
        // - Streak updates
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Friends',
              style: TextStyle(fontSize: 17, color: Colors.black, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            ...friends.take(3).map((friend) => _FriendRow(
              friend: friend,
              detail: 'Learning ${friend.learningLanguage ?? 'languages'}',
            )),
            if (friends.length > 3)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Text(
                  'And ${friends.length - 3} more friends',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.black54,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _FriendRow extends StatelessWidget {
  final Friend friend;
  final String detail;

  const _FriendRow({
    required this.friend,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: GestureDetector(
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
        child: Row(
          children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: AppTheme.indigo,
              backgroundImage: friend.profileImageUrl != null && friend.profileImageUrl!.startsWith('http')
                  ? NetworkImage(friend.profileImageUrl!)
                  : null,
              child: friend.profileImageUrl == null || !friend.profileImageUrl!.startsWith('http')
                  ? Text(
                      friend.name.isNotEmpty ? friend.name[0].toUpperCase() : '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                    friend.name,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                    overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      FutureBuilder<int>(
                        future: UserService.getUserStreak(friend.friendId),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const SizedBox(width: 24, height: 16, child: CircularProgressIndicator(strokeWidth: 2));
                          }
                          final streak = snapshot.data ?? 0;
                          return Row(
                            children: [
                              const SizedBox(width: 8),
                              Icon(Icons.local_fire_department, color: AppTheme.amber, size: 16),
                              const SizedBox(width: 2),
                              Text(
                                '$streak',
                                style: const TextStyle(fontSize: 14, color: AppTheme.amber, fontWeight: FontWeight.bold),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                  Text(
                    detail,
                    style: const TextStyle(fontSize: 14, color: Colors.black54),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
} 