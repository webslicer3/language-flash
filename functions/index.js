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
    schedule: 'every 10 minutes',
    region: 'europe-west1',
    timeZone: 'Europe/London',
  },
  async (event) => {
    const now = new Date();
    const currentMinutes = now.getHours() * 60 + now.getMinutes();
    // Create a set of all times in the last 10 minutes (e.g., ['23:51', '23:52', ..., '00:00'])
    const reminderTimes = [];
    for (let i = 0; i < 10; i++) {
      const minutesAgo = (currentMinutes - i + 1440) % 1440; // handle midnight wrap
      const hour = Math.floor(minutesAgo / 60).toString().padStart(2, '0');
      const minute = (minutesAgo % 60).toString().padStart(2, '0');
      reminderTimes.push(`${hour}:${minute}`);
    }

    const usersRef = getFirestore().collection('users');
    const snapshot = await usersRef
      .where('dailyReminderEnabled', '==', true)
      .get();

    for (const doc of snapshot.docs) {
      const data = doc.data();
      const reminderTime = data.dailyReminderTime;
      const fcmToken = data.fcmToken;
      const streak = data.dailyStreak || 0;

      if (
        reminderTime &&
        fcmToken &&
        reminderTime.length === 5 &&
        reminderTimes.includes(reminderTime.substring(0, 5))
      ) {
        const message = {
          notification: {
            title: 'Time to Practise!',
            body: `Time to practise today! Keep your ${streak} day streak going!`,
          },
          token: fcmToken,
          data: {
            screen: 'practice',
          },
        };

        try {
          await getMessaging().send(message);
          console.log(`Sent daily reminder to user ${doc.id} at ${reminderTime}`);
        } catch (error) {
          console.error(`Error sending reminder to user ${doc.id}:`, error);
        }
      }
    }
  }
);
