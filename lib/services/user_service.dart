import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static DateTime _stripTime(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static Future<int> getUserStreak(String? uid) async {
    final userId = uid ?? _auth.currentUser?.uid;
    if (userId == null) return 0;
    
    try {
        final userDoc = await _firestore.collection('users').doc(userId).get();
        
        // If document doesn't exist, return 0
        if (!userDoc.exists) {
            return 0;
        }
        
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
} 