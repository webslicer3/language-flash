import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/friend_models.dart';

class FriendService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Send a friend request
  static Future<bool> sendFriendRequest(String targetUsername) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      // Get current user's data
      final currentUserDoc = await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .get();
      
      if (!currentUserDoc.exists) return false;
      
      final currentUserData = currentUserDoc.data() as Map<String, dynamic>;
      final currentUsername = currentUserData['username'] as String?;
      
      if (currentUsername == null) return false;

      // Find target user by username
      final targetUserQuery = await _firestore
          .collection('users')
          .where('username', isEqualTo: targetUsername)
          .limit(1)
          .get();

      if (targetUserQuery.docs.isEmpty) return false;
      
      final targetUserDoc = targetUserQuery.docs.first;
      final targetUserData = targetUserDoc.data();
      
      // Check if trying to add yourself
      if (targetUserDoc.id == currentUser.uid) return false;

      // Check if already friends
      final existingFriend = await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('friends')
          .doc(targetUserDoc.id)
          .get();
      
      if (existingFriend.exists) return false;

      // Check if request already exists
      final existingRequest = await _firestore
          .collection('friendRequests')
          .where('fromUserId', isEqualTo: currentUser.uid)
          .where('toUserId', isEqualTo: targetUserDoc.id)
          .where('status', isEqualTo: 'pending')
          .limit(1)
          .get();

      if (existingRequest.docs.isNotEmpty) return false;

      // Create friend request
      await _firestore.collection('friendRequests').add({
        'fromUserId': currentUser.uid,
        'fromUsername': currentUsername,
        'fromName': currentUserData['name'] ?? '',
        'fromProfileImageUrl': currentUserData['profileImageUrl'],
        'toUserId': targetUserDoc.id,
        'toUsername': targetUsername,
        'toName': targetUserData['name'] ?? '',
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      print('Error sending friend request: $e');
      return false;
    }
  }

  // Get incoming friend requests
  static Stream<List<FriendRequest>> getIncomingRequests() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return Stream.value([]);

    return _firestore
        .collection('friendRequests')
        .where('toUserId', isEqualTo: currentUser.uid)
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => FriendRequest.fromFirestore(doc))
            .toList());
  }

  // Get outgoing friend requests
  static Stream<List<FriendRequest>> getOutgoingRequests() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return Stream.value([]);

    return _firestore
        .collection('friendRequests')
        .where('fromUserId', isEqualTo: currentUser.uid)
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => FriendRequest.fromFirestore(doc))
            .toList());
  }

  // Accept a friend request
  static Future<bool> acceptFriendRequest(String requestId) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      // Get the request
      final requestDoc = await _firestore
          .collection('friendRequests')
          .doc(requestId)
          .get();

      if (!requestDoc.exists) return false;

      final request = FriendRequest.fromFirestore(requestDoc);
      
      // Update request status
      await _firestore
          .collection('friendRequests')
          .doc(requestId)
          .update({
        'status': 'accepted',
        'respondedAt': FieldValue.serverTimestamp(),
      });

      // Add to both users' friends lists
      final batch = _firestore.batch();

      // Get current user's profile data
      final currentUserData = await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .get();
      final currentUserProfile = currentUserData.data() as Map<String, dynamic>;

      // Get other user's profile data
      final otherUserData = await _firestore
          .collection('users')
          .doc(request.fromUserId)
          .get();
      final otherUserProfile = otherUserData.data() as Map<String, dynamic>;

      // Add to current user's friends
      batch.set(
        _firestore
            .collection('users')
            .doc(currentUser.uid)
            .collection('friends')
            .doc(request.fromUserId),
        {
          'friendId': request.fromUserId,
          'name': request.fromName,
          'username': request.fromUsername,
          'nativeLanguage': otherUserProfile['nativeLanguage'],
          'learningLanguage': otherUserProfile['learningLanguage'],
          'profileImageUrl': otherUserProfile['profileImageUrl'],
          'addedAt': FieldValue.serverTimestamp(),
        },
      );

      // Add to other user's friends
      batch.set(
        _firestore
            .collection('users')
            .doc(request.fromUserId)
            .collection('friends')
            .doc(currentUser.uid),
        {
          'friendId': currentUser.uid,
          'name': request.toName,
          'username': request.toUsername,
          'nativeLanguage': currentUserProfile['nativeLanguage'],
          'learningLanguage': currentUserProfile['learningLanguage'],
          'profileImageUrl': currentUserProfile['profileImageUrl'],
          'addedAt': FieldValue.serverTimestamp(),
        },
      );

      await batch.commit();
      return true;
    } catch (e) {
      print('Error accepting friend request: $e');
      return false;
    }
  }

  // Decline a friend request
  static Future<bool> declineFriendRequest(String requestId) async {
    try {
      await _firestore
          .collection('friendRequests')
          .doc(requestId)
          .update({
        'status': 'declined',
        'respondedAt': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (e) {
      print('Error declining friend request: $e');
      return false;
    }
  }

  // Cancel an outgoing friend request
  static Future<bool> cancelFriendRequest(String requestId) async {
    try {
      await _firestore
          .collection('friendRequests')
          .doc(requestId)
          .delete();
      return true;
    } catch (e) {
      print('Error cancelling friend request: $e');
      return false;
    }
  }

  // Get friends list
  static Stream<List<Friend>> getFriends() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return Stream.value([]);

    return _firestore
        .collection('users')
        .doc(currentUser.uid)
        .collection('friends')
        .orderBy('addedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Friend.fromFirestore(doc))
            .toList());
  }

  // Remove a friend
  static Future<bool> removeFriend(String friendId) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      final batch = _firestore.batch();

      // Remove from current user's friends
      batch.delete(
        _firestore
            .collection('users')
            .doc(currentUser.uid)
            .collection('friends')
            .doc(friendId),
      );

      // Remove from other user's friends
      batch.delete(
        _firestore
            .collection('users')
            .doc(friendId)
            .collection('friends')
            .doc(currentUser.uid),
      );

      await batch.commit();
      return true;
    } catch (e) {
      print('Error removing friend: $e');
      return false;
    }
  }

  // Search for users by username
  static Future<List<UserProfile>> searchUsers(String query) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return [];

      // Search for users whose username starts with the query
      final usersQuery = await _firestore
          .collection('users')
          .where('username', isGreaterThanOrEqualTo: query)
          .where('username', isLessThan: query + '\uf8ff')
          .limit(10)
          .get();

      final users = <UserProfile>[];
      
      for (final doc in usersQuery.docs) {
        // Skip current user
        if (doc.id == currentUser.uid) continue;
        
        // Check if already friends
        final isFriend = await _firestore
            .collection('users')
            .doc(currentUser.uid)
            .collection('friends')
            .doc(doc.id)
            .get();
        
        if (isFriend.exists) continue;

        // Check if request already sent
        final requestSent = await _firestore
            .collection('friendRequests')
            .where('fromUserId', isEqualTo: currentUser.uid)
            .where('toUserId', isEqualTo: doc.id)
            .where('status', isEqualTo: 'pending')
            .limit(1)
            .get();

        users.add(UserProfile.fromFirestore(doc));
      }

      return users;
    } catch (e) {
      print('Error searching users: $e');
      return [];
    }
  }

  // Get user profile by ID
  static Future<UserProfile?> getUserProfile(String userId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(userId)
          .get();

      if (!doc.exists) return null;
      
      return UserProfile.fromFirestore(doc);
    } catch (e) {
      print('Error getting user profile: $e');
      return null;
    }
  }

  // Check if two users are friends
  static Future<bool> areFriends(String userId1, String userId2) async {
    try {
      final friendDoc = await _firestore
          .collection('users')
          .doc(userId1)
          .collection('friends')
          .doc(userId2)
          .get();

      return friendDoc.exists;
    } catch (e) {
      print('Error checking friendship: $e');
      return false;
    }
  }

  // Get pending request count
  static Stream<int> getPendingRequestCount() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return Stream.value(0);

    return _firestore
        .collection('friendRequests')
        .where('toUserId', isEqualTo: currentUser.uid)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }
} 