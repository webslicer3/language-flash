const admin = require('firebase-admin');

// Initialize Firebase Admin SDK
// You'll need to set up your service account key
// Update this path to point to your downloaded service account key
const serviceAccount = require('./serviceAccountKey.json');

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount)
});

const db = admin.firestore();

async function addUserTypeField() {
  try {
    console.log('Starting migration to add "type" field to all users...');
    
    // Get all users
    const usersSnapshot = await db.collection('users').get();
    
    if (usersSnapshot.empty) {
      console.log('No users found in the database.');
      return;
    }
    
    console.log(`Found ${usersSnapshot.size} users to update.`);
    
    // Update each user document
    const batch = db.batch();
    let updateCount = 0;
    
    usersSnapshot.docs.forEach((doc) => {
      const userData = doc.data();
      
      // Only add the type field if it doesn't already exist
      if (!userData.hasOwnProperty('type')) {
        batch.update(doc.ref, { type: 'user' });
        updateCount++;
      }
    });
    
    if (updateCount > 0) {
      await batch.commit();
      console.log(`Successfully updated ${updateCount} users with "type: 'user'" field.`);
    } else {
      console.log('All users already have the "type" field.');
    }
    
    console.log('Migration completed successfully!');
  } catch (error) {
    console.error('Error during migration:', error);
  } finally {
    // Close the connection
    process.exit(0);
  }
}

// Run the migration
addUserTypeField(); 