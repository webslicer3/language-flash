/**
 * Import function triggers from their respective submodules:
 *
 * const {onCall} = require("firebase-functions/v2/https");
 * const {onDocumentWritten} = require("firebase-functions/v2/firestore");
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');

initializeApp();

// Create and deploy your first functions
// https://firebase.google.com/docs/functions/get-started

// exports.helloWorld = onRequest((request, response) => {
//   logger.info("Hello logs!", {structuredData: true});
//   response.send("Hello from Firebase!");
// });

exports.notifyFriendRequest = onDocumentCreated({
  document: 'friendRequests/{requestId}',
  region: 'europe-west1',
}, async (event) => {
  const request = event.data.data();
  const recipientId = request.toUserId;
  const senderName = request.fromName || request.fromUsername || 'Someone';

  // Get recipient's FCM token
  const userDoc = await getFirestore().collection('users').doc(recipientId).get();
  const fcmToken = userDoc.get('fcmToken');
  if (!fcmToken) {
    console.log('No FCM token for user:', recipientId);
    return;
  }

  // Create notification message with data payload
  const message = {
    notification: {
      title: 'New Friend Request',
      body: `${senderName} sent you a friend request!`,
    },
    data: {
      screen: 'friendRequests',
    },
    token: fcmToken,
  };

  // Send notification
  try {
    await getMessaging().send(message);
    console.log('Notification sent to:', recipientId);
  } catch (error) {
    console.error('Error sending notification:', error);
  }
});

// Scheduled function to send daily practice reminders
exports.sendDailyPracticeReminders = onSchedule(
  {
    schedule: '*/10 * * * *',
    region: 'europe-west1',
    timeZone: 'Etc/UTC', // Use UTC for everything
  },
  async (event) => {
    const now = new Date();
    // Use UTC hours and minutes
    const currentHour = now.getUTCHours();
    const currentMinute = now.getUTCMinutes();
    console.log(`🕐 Function triggered at: ${now.toISOString()} (UTC)`);
    console.log(`🕐 Current UTC hour: ${currentHour}, Current UTC minute: ${currentMinute}`);
    
    // Create a set of all times in the last 10 minutes (UTC)
    const reminderTimes = [];
    for (let i = 0; i < 10; i++) {
      const minutesAgo = currentMinute - i;
      let hour = currentHour;
      
      // Handle negative minutes (previous hour)
      if (minutesAgo < 0) {
        hour = hour === 0 ? 23 : hour - 1; // Handle midnight wrap
        const adjustedMinute = minutesAgo + 60;
        const timeString = `${hour.toString().padStart(2, '0')}:${adjustedMinute.toString().padStart(2, '0')}`;
        reminderTimes.push(timeString);
      } else {
        const timeString = `${hour.toString().padStart(2, '0')}:${minutesAgo.toString().padStart(2, '0')}`;
        reminderTimes.push(timeString);
      }
    }
    
    console.log(`🔍 Checking for reminders in the last 10 minutes (UTC): ${reminderTimes.join(', ')}`);

    const usersRef = getFirestore().collection('users');
    const snapshot = await usersRef
      .where('dailyReminderEnabled', '==', true)
      .get();

    console.log(`👥 Found ${snapshot.docs.length} users with daily reminders enabled`);

    for (const doc of snapshot.docs) {
      const data = doc.data();
      const reminderTime = data.dailyReminderTime;
      const fcmToken = data.fcmToken;
      // Calculate streak from activityDates
      let streak = 0;
      const activityDates = data.activityDates || [];
      if (Array.isArray(activityDates) && activityDates.length > 0) {
        // Convert to sorted list of unique dates (YYYY-MM-DD)
        const dateList = Array.from(new Set(activityDates)).map(d => new Date(d.split('T')[0])).sort((a, b) => a - b);
        if (dateList.length > 0) {
          const today = new Date();
          today.setUTCHours(0,0,0,0);
          const yesterday = new Date(today);
          yesterday.setUTCDate(today.getUTCDate() - 1);
          let lastPracticeDay = dateList[dateList.length - 1];
          // If last practice was before yesterday, streak is 0
          if (lastPracticeDay < yesterday) {
            streak = 0;
          } else {
            streak = 1;
            for (let i = dateList.length - 2; i >= 0; i--) {
              const currentDay = dateList[i];
              const expectedPreviousDay = new Date(lastPracticeDay);
              expectedPreviousDay.setUTCDate(lastPracticeDay.getUTCDate() - 1);
              if (currentDay.getTime() === expectedPreviousDay.getTime()) {
                streak++;
                lastPracticeDay = currentDay;
              } else {
                break;
              }
            }
          }
        }
      }

      console.log(`\n👤 Checking user ${doc.id}:`);
      console.log(`   - reminderTime (UTC): ${reminderTime}`);
      console.log(`   - fcmToken: ${fcmToken ? 'present' : 'missing'}`);
      console.log(`   - streak: ${streak}`);

      if (
        reminderTime &&
        fcmToken &&
        reminderTime.length === 5 &&
        reminderTimes.includes(reminderTime.substring(0, 5))
      ) {
        console.log(`✅ MATCH! User ${doc.id} has reminder set for ${reminderTime} (UTC) which is in our time range`);
        
        // Create appropriate message based on streak
        let bodyMessage;
        if (streak > 0) {
          bodyMessage = `Time to practise today! Keep your ${streak} day streak going!`;
        } else {
          bodyMessage = `Time to practise today! Start building your learning streak!`;
        }
        
        const message = {
          notification: {
            title: 'Time to Practise!',
            body: bodyMessage,
          },
          token: fcmToken,
          data: {
            screen: 'practice',
          },
        };

        try {
          await getMessaging().send(message);
          console.log(`✅ SUCCESS: Sent daily reminder to user ${doc.id} at ${reminderTime} (UTC)`);
        } catch (error) {
          console.error(`❌ ERROR: Failed to send reminder to user ${doc.id}:`, error);
        }
      } else {
        if (!reminderTime) {
          console.log(`❌ User ${doc.id}: No reminder time set`);
        } else if (!fcmToken) {
          console.log(`❌ User ${doc.id}: No FCM token`);
        } else if (reminderTime.length !== 5) {
          console.log(`❌ User ${doc.id}: Invalid reminder time format: ${reminderTime}`);
        } else if (!reminderTimes.includes(reminderTime.substring(0, 5))) {
          console.log(`❌ User ${doc.id}: Reminder time ${reminderTime} (UTC) not in range ${reminderTimes.join(', ')}`);
        }
      }
    }
    
    console.log(`\n🏁 Function completed at: ${new Date().toISOString()} (UTC)`);
  }
);

