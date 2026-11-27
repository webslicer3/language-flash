# 📘 Firestore Database Schema: Language Learning App

This schema supports vocab lists, flashcards (including verbs with tense support), multi-field cards, and spaced repetition.

---

## 👤 users (collection)

**Document ID:** `{userId}` (auto-generated or based on Firebase Auth UID)

| Field               | Type      | Description                            |
|--------------------|-----------|----------------------------------------|
| name               | string    | User's display name                    |
| username           | string    | Unique username for friend requests    |
| email              | string    | User's email address                   |
| nativeLanguage     | string    | User's native language                 |
| learningLanguage   | string    | Primary language being learned         |
| profileImageUrl    | string    | URL to user's profile picture          |
| createdAt          | timestamp | When the account was created          |
| showVerbOption     | boolean   | User preference for verb display       |
| defaultPrivacy     | string    | Default privacy for new lists         |
| activityDates      | array     | Array of dates user was active         |
| srsMigration       | number    | FSRS backfill version applied to this user's words (1 = done) |
| dailyPracticeCounts| map       | Daily practice counts for streaks      |
| type               | string    | User type ('user' or 'admin')          |

---

### 👥 friends (subcollection)

**Path:** `users/{userId}/friends/{friendId}`

| Field         | Type      | Description                             |
|---------------|-----------|-----------------------------------------|
| friendId      | string    | ID of the friend                        |
| name          | string    | Friend's display name                   |
| username      | string    | Friend's username                       |
| nativeLanguage| string    | Friend's native language                |
| learningLanguage| string   | Friend's learning language              |
| addedAt       | timestamp | When friendship was established         |
| lastActivity  | timestamp | Friend's last activity                  |

---

### 📚 vocabLists (subcollection)

**Path:** `users/{userId}/vocabLists/{listId}`

| Field         | Type      | Description                             |
|---------------|-----------|-----------------------------------------|
| title         | string    | Name of the vocab list (e.g. "Greek Basics") |
| language      | string    | e.g. "Greek"                            |
| languageCode  | string    | e.g. "el" (ISO 639-1 code)              |
| tags          | array     | Optional: ["Travel", "Beginner"]       |
| privacy       | string    | "private", "friends", or "public"       |
| createdAt     | timestamp | When the list was created              |
| lastAccessed  | timestamp | When list was last accessed             |
| totalReviews  | number    | Total number of reviews on this list    |
| suggested_list| boolean   | Whether this list is suggested by admin |

---

### 🔤 words (subcollection)

**Path:** `users/{userId}/vocabLists/{listId}/words/{wordId}`

| Field         | Type      | Description                             |
|---------------|-----------|-----------------------------------------|
| target        | string    | The word in the language being learned  |
| native        | string    | The meaning in the user's native language |
| notes         | string    | Optional notes or context               |
| imageUrl      | string    | Optional image reference                |
| audioUrl      | string    | Optional pronunciation audio            |
| isVerb        | boolean   | Whether this word is a verb             |
| past          | string    | Past tense (if verb)                    |
| present       | string    | Present tense (if verb)                 |
| future        | string    | Future tense (if verb)                  |
| gender        | string    | Optional (e.g., "m", "f", "n")          |
| hardness      | number    | Difficulty 0-20 (10 = new). Derived from FSRS `srs.difficulty`; kept for sorting and legacy screens |
| createdAt     | timestamp | When the word was added to the list     |
| lastReviewed  | timestamp | Last flashcard or quiz rating |
| due           | timestamp | FSRS: when the word is next due. Top level so "Due today" is an indexed query |
| srs           | map       | FSRS card state: `state` (1 learning, 2 review, 3 relearning), `step`, `stability` (days), `difficulty` (1-10), `lastReview`, `reps`, `lapses` |
| example       | string    | AI-generated example sentence in the target language (cached; generated once via gpt-4o-mini) |
| exampleTranslation | string | Translation of `example` into the native language |

---

## 🤝 friendRequests (collection)

**Document ID:** `{requestId}` (auto-generated)

| Field         | Type      | Description                             |
|---------------|-----------|-----------------------------------------|
| fromUserId    | string    | ID of user sending request              |
| fromUsername  | string    | Username of sender                      |
| fromName      | string    | Display name of sender                  |
| toUserId      | string    | ID of user receiving request            |
| toUsername    | string    | Username of receiver                    |
| toName        | string    | Display name of receiver                |
| status        | string    | "pending", "accepted", "declined"       |
| createdAt     | timestamp | When request was sent                   |
| respondedAt   | timestamp | When request was accepted/declined      |

---

## 🃏 flashcards (collection)

**Path:** `users/{userId}/flashcards/{cardId}`

| Field          | Type      | Description                              |
|----------------|-----------|------------------------------------------|
| type           | string    | "basic" | "verb" | "multi"              |
| front          | string    | Front side of the flashcard              |
| back           | string    | Back (used for "basic" type)             |
| past           | string    | Past tense (if "verb")                   |
| present        | string    | Present tense (if "verb")                |
| future         | string    | Future tense (if "verb")                 |
| backFields     | array     | List of labeled fields (for "multi")     |
| direction      | string    | "wordToTranslation" \| "translationToWord" \| "both" |
| sourceListId   | string    | ID of the vocab list it came from        |
| language       | string    | Human-readable language name (e.g., "Greek") |
| languageCode   | string    | ISO 639-1 code (e.g., "el")              |

| interval       | number    | Review interval in days                  |
| dueDate        | timestamp | When it's next due                       |
| lastReviewed   | timestamp | When it was last reviewed                |
| createdAt      | timestamp | When it was created                      |

---

## 📊 progressStats (document)

**Path:** `users/{userId}/progressStats`

| Field                    | Type      | Description                            |
|-------------------------|-----------|----------------------------------------|
| totalFlashcardsReviewed | number    | Total number of reviewed flashcards    |
| dailyStreak             | number    | Current review streak                  |
| lastReviewDate          | timestamp | Last date of review activity           |
| wordsLearned            | number    | Number of words marked as learned      |

---

## 🔍 Indexes Required

For optimal performance, create these composite indexes:

1. **friendRequests collection:**
   - `toUserId` + `status` + `createdAt` (descending)
   - `fromUserId` + `status` + `createdAt` (descending)

2. **users collection:**
   - `username` (for unique username lookups)

3. **vocabLists subcollection:**
   - `privacy` + `language` + `createdAt` (for public/friends lists)
   - `suggested_list` + `privacy` + `language` + `createdAt` (for suggested community lists)
