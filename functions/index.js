/**
 * Import function triggers from their respective submodules:
 *
 * const {onCall} = require("firebase-functions/v2/https");
 * const {onDocumentWritten} = require("firebase-functions/v2/firestore");
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

const { onDocumentCreated } = require('firebase-functions/v2/firestore');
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
