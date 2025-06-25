import 'package:cloud_firestore/cloud_firestore.dart';

class FriendRequest {
  final String id;
  final String fromUserId;
  final String fromUsername;
  final String fromName;
  final String? fromProfileImageUrl;
  final String toUserId;
  final String toUsername;
  final String toName;
  final String status; // 'pending', 'accepted', 'declined'
  final DateTime createdAt;
  final DateTime? respondedAt;

  FriendRequest({
    required this.id,
    required this.fromUserId,
    required this.fromUsername,
    required this.fromName,
    this.fromProfileImageUrl,
    required this.toUserId,
    required this.toUsername,
    required this.toName,
    required this.status,
    required this.createdAt,
    this.respondedAt,
  });

  factory FriendRequest.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return FriendRequest(
      id: doc.id,
      fromUserId: data['fromUserId'] ?? '',
      fromUsername: data['fromUsername'] ?? '',
      fromName: data['fromName'] ?? '',
      fromProfileImageUrl: data['fromProfileImageUrl'],
      toUserId: data['toUserId'] ?? '',
      toUsername: data['toUsername'] ?? '',
      toName: data['toName'] ?? '',
      status: data['status'] ?? 'pending',
      createdAt: data['createdAt'] != null 
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(), // Default to current time if null
      respondedAt: data['respondedAt'] != null 
          ? (data['respondedAt'] as Timestamp).toDate() 
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'fromUserId': fromUserId,
      'fromUsername': fromUsername,
      'fromName': fromName,
      'fromProfileImageUrl': fromProfileImageUrl,
      'toUserId': toUserId,
      'toUsername': toUsername,
      'toName': toName,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
      if (respondedAt != null) 'respondedAt': Timestamp.fromDate(respondedAt!),
    };
  }

  FriendRequest copyWith({
    String? id,
    String? fromUserId,
    String? fromUsername,
    String? fromName,
    String? fromProfileImageUrl,
    String? toUserId,
    String? toUsername,
    String? toName,
    String? status,
    DateTime? createdAt,
    DateTime? respondedAt,
  }) {
    return FriendRequest(
      id: id ?? this.id,
      fromUserId: fromUserId ?? this.fromUserId,
      fromUsername: fromUsername ?? this.fromUsername,
      fromName: fromName ?? this.fromName,
      fromProfileImageUrl: fromProfileImageUrl ?? this.fromProfileImageUrl,
      toUserId: toUserId ?? this.toUserId,
      toUsername: toUsername ?? this.toUsername,
      toName: toName ?? this.toName,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      respondedAt: respondedAt ?? this.respondedAt,
    );
  }
}

class Friend {
  final String friendId;
  final String name;
  final String username;
  final String? nativeLanguage;
  final String? learningLanguage;
  final String? profileImageUrl;
  final DateTime addedAt;
  final DateTime? lastActivity;

  Friend({
    required this.friendId,
    required this.name,
    required this.username,
    this.nativeLanguage,
    this.learningLanguage,
    this.profileImageUrl,
    required this.addedAt,
    this.lastActivity,
  });

  factory Friend.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Friend(
      friendId: doc.id,
      name: data['name'] ?? '',
      username: data['username'] ?? '',
      nativeLanguage: data['nativeLanguage'],
      learningLanguage: data['learningLanguage'],
      profileImageUrl: data['profileImageUrl'],
      addedAt: data['addedAt'] != null 
          ? (data['addedAt'] as Timestamp).toDate()
          : DateTime.now(), // Default to current time if null
      lastActivity: data['lastActivity'] != null 
          ? (data['lastActivity'] as Timestamp).toDate() 
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'friendId': friendId,
      'name': name,
      'username': username,
      'nativeLanguage': nativeLanguage,
      'learningLanguage': learningLanguage,
      'profileImageUrl': profileImageUrl,
      'addedAt': Timestamp.fromDate(addedAt),
      if (lastActivity != null) 'lastActivity': Timestamp.fromDate(lastActivity!),
    };
  }
}

class UserProfile {
  final String userId;
  final String name;
  final String username;
  final String? nativeLanguage;
  final String? learningLanguage;
  final String? profileImageUrl;
  final DateTime createdAt;
  final int? dailyStreak;
  final DateTime? lastActivity;

  UserProfile({
    required this.userId,
    required this.name,
    required this.username,
    this.nativeLanguage,
    this.learningLanguage,
    this.profileImageUrl,
    required this.createdAt,
    this.dailyStreak,
    this.lastActivity,
  });

  factory UserProfile.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserProfile(
      userId: doc.id,
      name: data['name'] ?? '',
      username: data['username'] ?? '',
      nativeLanguage: data['nativeLanguage'],
      learningLanguage: data['learningLanguage'],
      profileImageUrl: data['profileImageUrl'],
      createdAt: data['createdAt'] != null 
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(), // Default to current time if null
      dailyStreak: data['dailyStreak'],
      lastActivity: data['lastActivity'] != null 
          ? (data['lastActivity'] as Timestamp).toDate() 
          : null,
    );
  }
} 