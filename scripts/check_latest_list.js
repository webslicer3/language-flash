const admin = require('firebase-admin');

const serviceAccount = require('./serviceAccountKey.json');

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
});

const db = admin.firestore();

function formatTimestamp(value) {
  if (!value) return 'unknown';
  if (value.toDate) return value.toDate().toISOString();
  return String(value);
}

async function checkLatestList() {
  const usersSnapshot = await db.collection('users').get();
  if (usersSnapshot.empty) {
    console.log('No users found.');
    return;
  }

  let latestList = null;

  for (const userDoc of usersSnapshot.docs) {
    const listsSnapshot = await userDoc.ref
      .collection('vocabLists')
      .orderBy('createdAt', 'desc')
      .limit(1)
      .get();

    if (listsSnapshot.empty) continue;

    const listDoc = listsSnapshot.docs[0];
    const listData = listDoc.data();
    const createdAt = listData.createdAt;

    if (
      !latestList ||
      (createdAt &&
        (!latestList.createdAt || createdAt.toMillis() > latestList.createdAt.toMillis()))
    ) {
      latestList = {
        userId: userDoc.id,
        listId: listDoc.id,
        listData,
        createdAt,
        ref: listDoc.ref,
      };
    }
  }

  if (!latestList) {
    console.log('No vocab lists found.');
    return;
  }

  const wordsSnapshot = await latestList.ref.collection('words').get();

  let validWords = 0;
  let invalidWords = 0;
  const sampleWords = [];

  for (const wordDoc of wordsSnapshot.docs) {
    const data = wordDoc.data();
    const hasTarget = data.target !== undefined && String(data.target).trim() !== '';
    const hasNative = data.native !== undefined && String(data.native).trim() !== '';
    const hasLegacyWord = data.word !== undefined;
    const hasLegacyTranslation = data.translation !== undefined;

    const isValid = hasTarget && hasNative && !hasLegacyWord && !hasLegacyTranslation;
    if (isValid) validWords++;
    else invalidWords++;

    if (sampleWords.length < 5) {
      sampleWords.push({
        id: wordDoc.id,
        target: data.target ?? data.word ?? '(missing)',
        native: data.native ?? data.translation ?? '(missing)',
        hasLegacyWord,
        hasLegacyTranslation,
        createdAt: formatTimestamp(data.createdAt),
      });
    }
  }

  console.log('\nMost recent vocab list check');
  console.log('============================');
  console.log(`User ID:      ${latestList.userId}`);
  console.log(`List ID:      ${latestList.listId}`);
  console.log(`Title:        ${latestList.listData.title ?? '(untitled)'}`);
  console.log(`Language:     ${latestList.listData.language ?? '(unknown)'}`);
  console.log(`Created at:   ${formatTimestamp(latestList.createdAt)}`);
  console.log(`Word count:   ${wordsSnapshot.size}`);
  console.log(`Valid words:  ${validWords}`);
  console.log(`Invalid words:${invalidWords}`);

  console.log('\nSample words:');
  for (const word of sampleWords) {
    console.log(`- target: "${word.target}" | native: "${word.native}"`);
    if (word.hasLegacyWord || word.hasLegacyTranslation) {
      console.log(
        `  warning: legacy fields still present (word=${word.hasLegacyWord}, translation=${word.hasLegacyTranslation})`
      );
    }
  }

  if (wordsSnapshot.size === 0) {
    console.log('\nResult: List exists but has no words saved yet.');
  } else if (invalidWords === 0) {
    console.log('\nResult: Latest list is saving correctly with target/native fields.');
  } else {
    console.log('\nResult: Some words in the latest list are not saved correctly.');
  }
}

checkLatestList()
  .catch((error) => {
    console.error('Check failed:', error);
    process.exit(1);
  })
  .finally(() => process.exit(0));
