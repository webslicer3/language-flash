const admin = require('firebase-admin');

const serviceAccount = require('./serviceAccountKey.json');

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
});

const db = admin.firestore();

const BATCH_SIZE = 400;

async function renameWordFields() {
  try {
    console.log('Starting migration: word/translation -> target/native...');

    const usersSnapshot = await db.collection('users').get();
    if (usersSnapshot.empty) {
      console.log('No users found.');
      return;
    }

    let updateCount = 0;
    let batch = db.batch();
    let batchCount = 0;

    for (const userDoc of usersSnapshot.docs) {
      const listsSnapshot = await userDoc.ref.collection('vocabLists').get();

      for (const listDoc of listsSnapshot.docs) {
        const wordsSnapshot = await listDoc.ref.collection('words').get();

        for (const wordDoc of wordsSnapshot.docs) {
          const data = wordDoc.data();
          const hasLegacy =
            data.word !== undefined || data.translation !== undefined;
          const needsTarget = data.target === undefined && data.word !== undefined;
          const needsNative =
            data.native === undefined && data.translation !== undefined;

          if (!hasLegacy && !needsTarget && !needsNative) {
            continue;
          }

          const update = {};
          if (needsTarget) update.target = data.word;
          if (needsNative) update.native = data.translation;
          update.word = admin.firestore.FieldValue.delete();
          update.translation = admin.firestore.FieldValue.delete();

          batch.update(wordDoc.ref, update);
          updateCount++;
          batchCount++;

          if (batchCount >= BATCH_SIZE) {
            await batch.commit();
            console.log(`Committed batch (${updateCount} words updated so far)...`);
            batch = db.batch();
            batchCount = 0;
          }
        }
      }
    }

    if (batchCount > 0) {
      await batch.commit();
    }

    console.log(`Migration complete. Updated ${updateCount} word documents.`);
  } catch (error) {
    console.error('Error during migration:', error);
  } finally {
    process.exit(0);
  }
}

renameWordFields();
