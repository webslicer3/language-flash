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
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { defineSecret } = require('firebase-functions/params');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const crypto = require('node:crypto');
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

// ---------------------------------------------------------------------------
// AI generation callables (OpenAI key lives only server-side as a secret)
// ---------------------------------------------------------------------------

const OPENAI_API_KEY = defineSecret('OPENAI_API_KEY');
const OPENAI_MODEL = 'gpt-4o-mini';
const DAILY_LIST_LIMIT = 10;
const DAILY_EXAMPLE_LIMIT = 100;
const OUT_OF_CREDITS_MSG = 'AI is temporarily unavailable: the service is out of credits.';

function requireAuth(request) {
  if (!request.auth || !request.auth.uid) {
    throw new HttpsError('unauthenticated', 'You must be signed in to use AI features.');
  }
  return request.auth.uid;
}

function requireString(value, name, maxLen) {
  if (typeof value !== 'string' || value.trim().length === 0) {
    throw new HttpsError('invalid-argument', `"${name}" must be a non-empty string.`);
  }
  const trimmed = value.trim();
  if (trimmed.length > maxLen) {
    throw new HttpsError('invalid-argument', `"${name}" must be at most ${maxLen} characters.`);
  }
  return trimmed;
}

function todayUtc() {
  return new Date().toISOString().slice(0, 10); // YYYY-MM-DD (UTC)
}

// Transactionally consume one unit of the user's daily quota for `field`.
// Counts reset when the stored date is not today (UTC).
async function consumeQuota(uid, field, limit, friendlyMessage) {
  const db = getFirestore();
  const ref = db.collection('aiQuota').doc(uid);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const today = todayUtc();
    let data = snap.exists ? snap.data() : {};
    if (data.date !== today) {
      data = { date: today, listGens: 0, exampleGens: 0 };
    }
    const used = Number(data[field]) || 0;
    if (used >= limit) {
      throw new HttpsError('resource-exhausted', friendlyMessage);
    }
    tx.set(ref, {
      date: today,
      listGens: Number(data.listGens) || 0,
      exampleGens: Number(data.exampleGens) || 0,
      [field]: used + 1,
      updatedAt: FieldValue.serverTimestamp(),
    });
  });
}

async function callOpenAI(prompt, { maxTokens, jsonObject = false } = {}) {
  const body = {
    model: OPENAI_MODEL,
    messages: [{ role: 'user', content: prompt }],
    temperature: 0.7,
  };
  if (maxTokens) body.max_tokens = maxTokens;
  if (jsonObject) body.response_format = { type: 'json_object' };

  let res;
  try {
    res = await fetch('https://api.openai.com/v1/chat/completions', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${OPENAI_API_KEY.value()}`,
      },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(50000),
    });
  } catch (err) {
    console.error('OpenAI request failed:', err && err.name);
    throw new HttpsError('unavailable', 'AI service could not be reached. Please try again.');
  }

  if (!res.ok) {
    let errCode = '';
    try {
      const errBody = await res.json();
      errCode = (errBody && errBody.error && (errBody.error.code || errBody.error.type)) || '';
    } catch (_) { /* ignore */ }
    console.error(`OpenAI error: status=${res.status} code=${errCode}`);
    if (res.status === 429 || errCode === 'insufficient_quota') {
      throw new HttpsError('resource-exhausted', OUT_OF_CREDITS_MSG);
    }
    throw new HttpsError('internal', 'AI generation failed. Please try again.');
  }

  const json = await res.json();
  const content = json && json.choices && json.choices[0] &&
    json.choices[0].message && json.choices[0].message.content;
  if (typeof content !== 'string') {
    throw new HttpsError('internal', 'AI returned an empty response.');
  }
  return content;
}

function stripCodeFences(text) {
  let t = text.trim();
  t = t.replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/, '');
  return t.trim();
}

function parseJsonArray(text) {
  const t = stripCodeFences(text);
  try {
    return JSON.parse(t);
  } catch (_) {
    const start = t.indexOf('[');
    const end = t.lastIndexOf(']');
    if (start !== -1 && end > start) {
      return JSON.parse(t.slice(start, end + 1));
    }
    throw new Error('No JSON array found');
  }
}

function parseJsonObject(text) {
  const t = stripCodeFences(text);
  try {
    return JSON.parse(t);
  } catch (_) {
    const start = t.indexOf('{');
    const end = t.lastIndexOf('}');
    if (start !== -1 && end > start) {
      return JSON.parse(t.slice(start, end + 1));
    }
    throw new Error('No JSON object found');
  }
}

exports.generateVocabList = onCall({
  region: 'europe-west1',
  secrets: [OPENAI_API_KEY],
  timeoutSeconds: 60,
}, async (request) => {
  const uid = requireAuth(request);
  const data = request.data || {};
  const language = requireString(data.language, 'language', 50);
  const topic = requireString(data.topic, 'topic', 200);

  let excludeWords = data.excludeWords == null ? [] : data.excludeWords;
  if (!Array.isArray(excludeWords)) {
    throw new HttpsError('invalid-argument', '"excludeWords" must be an array of strings.');
  }
  if (excludeWords.length > 500) {
    throw new HttpsError('invalid-argument', '"excludeWords" may contain at most 500 entries.');
  }
  excludeWords = excludeWords
    .filter((w) => typeof w === 'string')
    .map((w) => w.trim().slice(0, 100))
    .filter((w) => w.length > 0);

  await consumeQuota(uid, 'listGens', DAILY_LIST_LIMIT,
    `You've reached today's limit of ${DAILY_LIST_LIMIT} AI-generated lists. Please try again tomorrow.`);

  const excludeText = excludeWords.length > 0 ? excludeWords.join(', ') : 'none';
  const prompt =
    `Generate exactly a JSON array of 30 objects. Each object must have the keys "target" ` +
    `(a word in ${language}) and "native" (its English translation). ` +
    `All words must relate to the topic: ${topic}. ` +
    `Do not include any of these words: ${excludeText}. ` +
    `Respond with only the JSON array and no text outside the JSON array.`;

  const content = await callOpenAI(prompt, { maxTokens: 2000 });

  let parsed;
  try {
    parsed = parseJsonArray(content);
  } catch (err) {
    console.error('Failed to parse vocab list response');
    throw new HttpsError('internal', 'AI returned an invalid response. Please try again.');
  }
  if (!Array.isArray(parsed)) {
    throw new HttpsError('internal', 'AI returned an invalid response. Please try again.');
  }

  const words = parsed
    .filter((w) => w && typeof w.target === 'string' && typeof w.native === 'string')
    .map((w) => ({ target: w.target.trim(), native: w.native.trim() }))
    .filter((w) => w.target && w.native)
    .slice(0, 30);

  return { words };
});

exports.generateExample = onCall({
  region: 'europe-west1',
  secrets: [OPENAI_API_KEY],
  timeoutSeconds: 30,
}, async (request) => {
  const uid = requireAuth(request);
  const data = request.data || {};
  const target = requireString(data.target, 'target', 100);
  const native = requireString(data.native, 'native', 200);
  const language = requireString(data.language, 'language', 50);

  const db = getFirestore();
  const cacheId = crypto.createHash('sha1')
    .update(`${language.toLowerCase()}|${target.toLowerCase().trim()}`)
    .digest('hex');
  const cacheRef = db.collection('exampleCache').doc(cacheId);

  // Global cache first: cached hits do not count against the user's quota.
  const cached = await cacheRef.get();
  if (cached.exists) {
    const c = cached.data();
    if (c && typeof c.example === 'string' && typeof c.exampleTranslation === 'string') {
      return { example: c.example, exampleTranslation: c.exampleTranslation, cached: true };
    }
  }

  await consumeQuota(uid, 'exampleGens', DAILY_EXAMPLE_LIMIT,
    `You've reached today's limit of ${DAILY_EXAMPLE_LIMIT} AI example sentences. Please try again tomorrow.`);

  const prompt =
    `Write one short, simple example sentence in ${language} using the word "${target}" ` +
    `(meaning "${native}" in English), suitable for a language learner, plus its English translation. ` +
    `Respond only as JSON: {"example": "...", "translation": "..."}`;

  const content = await callOpenAI(prompt, { maxTokens: 200, jsonObject: true });

  let parsed;
  try {
    parsed = parseJsonObject(content);
  } catch (err) {
    console.error('Failed to parse example response');
    throw new HttpsError('internal', 'AI returned an invalid response. Please try again.');
  }
  const example = parsed && typeof parsed.example === 'string' ? parsed.example.trim() : '';
  const exampleTranslation = parsed && typeof parsed.translation === 'string' ? parsed.translation.trim() : '';
  if (!example || !exampleTranslation) {
    throw new HttpsError('internal', 'AI returned an invalid response. Please try again.');
  }

  await cacheRef.set({
    example,
    exampleTranslation,
    language,
    target,
    createdAt: FieldValue.serverTimestamp(),
  });

  return { example, exampleTranslation, cached: false };
});
