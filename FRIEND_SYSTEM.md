# 🤝 Friend System Documentation

## Overview

The Language Flash app now includes a comprehensive friend system that allows users to connect with other language learners, share their progress, and collaborate on their learning journey.

## Features

### 1. Friend Requests
- **Send Requests**: Search for users by username and send friend requests
- **Accept/Decline**: Handle incoming friend requests with accept or decline options
- **Cancel Requests**: Cancel outgoing requests that haven't been responded to yet
- **Request Notifications**: Visual indicators show pending request counts

### 2. Friends Management
- **Friends List**: View all accepted friends with their basic information
- **Remove Friends**: Remove friends from your list (removes from both users)
- **Friend Profiles**: See friends' native and learning languages

### 3. Friend Discovery
- **Username Search**: Search for users by their unique username
- **Real-time Results**: See search results as you type
- **Duplicate Prevention**: System prevents duplicate requests and self-friending

### 4. Social Features
- **Dashboard Integration**: Friends appear on the dashboard with activity
- **Privacy Support**: Lists can be set to "Friends Only" visibility
- **Activity Tracking**: See friends' learning progress (future enhancement)

## Database Structure

### Collections

#### `friendRequests` (top-level collection)
- Stores all friend requests with status tracking
- Fields: fromUserId, fromUsername, fromName, toUserId, toUsername, toName, status, createdAt, respondedAt

#### `users/{userId}/friends` (subcollection)
- Stores accepted friendships for each user
- Fields: friendId, name, username, nativeLanguage, learningLanguage, addedAt, lastActivity

### Indexes Required

For optimal performance, create these Firestore indexes:

1. **friendRequests collection:**
   - `toUserId` + `status` + `createdAt` (descending)
   - `fromUserId` + `status` + `createdAt` (descending)

2. **users collection:**
   - `username` (for unique username lookups)

## User Interface

### Profile Screen
- **Friends Section**: Shows current friends with remove options
- **Add Friend Button**: Opens friend search screen
- **Request Badge**: Shows pending request count in app bar
- **Request Button**: Opens friend requests screen

### Friend Search Screen
- **Search Bar**: Enter username to find users
- **User Cards**: Display user info with add friend button
- **Real-time Search**: Results update as you type

### Friend Requests Screen
- **Tabbed Interface**: Separate tabs for incoming and outgoing requests
- **Action Buttons**: Accept/decline for incoming, cancel for outgoing
- **Time Stamps**: Shows when requests were sent

## Usage Guide

### Adding Friends
1. Go to Profile screen
2. Tap the "+" button next to "Friends"
3. Enter a username in the search bar
4. Tap "Add Friend" on the desired user
5. Wait for them to accept your request

### Managing Requests
1. Tap the people icon in the Profile app bar
2. View incoming requests in the "Incoming" tab
3. Accept or decline requests as desired
4. View outgoing requests in the "Outgoing" tab
5. Cancel pending requests if needed

### Removing Friends
1. Go to Profile screen
2. Find the friend in your friends list
3. Tap the three-dot menu
4. Select "Remove Friend"
5. Confirm the action

## Technical Implementation

### Key Files
- `lib/models/friend_models.dart` - Data models for friends and requests
- `lib/services/friend_service.dart` - Business logic for friend operations
- `lib/screens/friend_search_screen.dart` - User search interface
- `lib/screens/friend_requests_screen.dart` - Request management interface
- `lib/widgets/friend_activity_widget.dart` - Dashboard friend display

### Service Methods
- `sendFriendRequest()` - Send a new friend request
- `acceptFriendRequest()` - Accept an incoming request
- `declineFriendRequest()` - Decline an incoming request
- `cancelFriendRequest()` - Cancel an outgoing request
- `removeFriend()` - Remove an existing friend
- `searchUsers()` - Search for users by username
- `getFriends()` - Get current user's friends list
- `getPendingRequestCount()` - Get count of pending requests

## Future Enhancements

### Planned Features
1. **Friend Activity Feed**: Show friends' recent learning activity
2. **Shared Lists**: Allow friends to share vocab lists
3. **Study Groups**: Create groups for collaborative learning
4. **Friend Challenges**: Compete with friends on learning goals
5. **Push Notifications**: Notify users of friend activity
6. **Friend Recommendations**: Suggest friends based on learning languages

### Activity Tracking
- Quiz completion notifications
- New word additions
- Streak achievements
- Study session summaries

## Security Considerations

### Data Privacy
- Users can only see friends' basic profile information
- Private lists remain private even to friends
- Username searches are limited to prevent abuse
- Request spam is prevented by duplicate checking

### Firestore Rules
Ensure your Firestore security rules allow:
- Users to read/write their own friend requests
- Users to read/write their own friends subcollection
- Users to read public user profiles for search
- Users to read friends' basic profile data

## Testing

### Test Scenarios
1. Send friend request to existing user
2. Accept friend request from another user
3. Decline friend request
4. Cancel outgoing request
5. Remove existing friend
6. Search for users by username
7. Handle duplicate requests
8. Test with non-existent usernames

### Edge Cases
- Self-friending prevention
- Duplicate request prevention
- Username validation
- Network error handling
- Concurrent request handling 