# 📘 Firestore Database Schema: Language Learning App

This schema supports vocab lists, flashcards (including verbs with tense support), multi-field cards, and spaced repetition.

---

## 👤 users (collection)

**Document ID:** `{userId}` (auto-generated or based on Firebase Auth UID)

| Field               | Type      | Description                            |
|--------------------|-----------|----------------------------------------|
| name               | string    | User's display name                    |
| email              | string    | User's email address                   |
| createdAt          | timestamp | When the account was created          |
| preferredLanguage  | string    | Optional: for UI localization         |

---

### 📚 vocabLists (subcollection)

**Path:** `users/{userId}/vocabLists/{listId}`

| Field         | Type      | Description                             |
|---------------|-----------|-----------------------------------------|
| title         | string    | Name of the vocab list (e.g. "Greek Basics") |
| language      | string    | e.g. "Greek"                            |
| languageCode  | string    | e.g. "el" (ISO 639-1 code)              |
| tags          | array     | Optional: ["Travel", "Beginner"]       |
| createdAt     | timestamp | When the list was created              |

---

### 🔤 words (subcollection)

**Path:** `users/{userId}/vocabLists/{listId}/words/{wordId}`

| Field         | Type      | Description                             |
|---------------|-----------|-----------------------------------------|
| word          | string    | The word being learned                  |
| translation   | string    | Its translation                         |
| notes         | string    | Optional notes or context               |
| imageUrl      | string    | Optional image reference                |
| audioUrl      | string    | Optional pronunciation audio            |
| isVerb        | boolean   | Whether this word is a verb             |
| past          | string    | Past tense (if verb)                    |
| present       | string    | Present tense (if verb)                 |
| future        | string    | Future tense (if verb)                  |
| gender        | string    | Optional (e.g., "m", "f", "n")          |
| ease          | number    | Ease factor for spaced repetition (default: 2.5) |
| createdAt     | timestamp | When the word was added to the list     |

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
| ease           | number    | Ease factor for spaced repetition        |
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
