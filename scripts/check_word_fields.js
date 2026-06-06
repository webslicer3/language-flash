const admin = require('firebase-admin');

const serviceAccount = require('./serviceAccountKey.json');

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
});

const db = admin.firestore();

async function checkWordFields() {
  let total = 0;
  let withTargetNative = 0;
  let withLegacyOnly = 0;
  let withBoth = 0;
  let withNeither = 0;

  const usersSnapshot = await db.collection('users').get();

  for (const userDoc of usersSnapshot.docs) {
    const listsSnapshot = await userDoc.ref.collection('vocabLists').get();

    for (const listDoc of listsSnapshot.docs) {
      const wordsSnapshot = await listDoc.ref.collection('words').get();

      for (const wordDoc of wordsSnapshot.docs) {
        total++;
        const data = wordDoc.data();
        const hasNew = data.target !== undefined || data.native !== undefined;
        const hasLegacy = data.word !== undefined || data.translation !== undefined;

        if (hasNew && !hasLegacy) withTargetNative++;
        else if (!hasNew && hasLegacy) withLegacyOnly++;
        else if (hasNew && hasLegacy) withBoth++;
        else withNeither++;
      }
    }
  }

  console.log('\nWord field migration check');
  console.log('==========================');
  console.log(`Total words checked:        ${total}`);
  console.log(`Using target/native only:   ${withTargetNative}`);
  console.log(`Still using word/translation only: ${withLegacyOnly}`);
  console.log(`Has both old and new fields: ${withBoth}`);
  console.log(`Missing both field sets:    ${withNeither}`);

  if (withLegacyOnly === 0 && withBoth === 0 && total > 0) {
    console.log('\nResult: Migration looks complete.');
  } else if (total === 0) {
    console.log('\nResult: No words found in the database.');
  } else {
    console.log('\nResult: Some words may still need migrating.');
  }
}

checkWordFields()
  .catch((error) => {
    console.error('Check failed:', error);
    process.exit(1);
  })
  .finally(() => process.exit(0));
