# Migration Scripts

This directory contains scripts for database migrations and maintenance.

## add_user_type_field.js

This script adds the `type` field to all existing user documents in Firestore.

### Prerequisites

1. Install Firebase Admin SDK:
   ```bash
   npm install firebase-admin
   ```

2. Download your Firebase service account key:
   - Go to Firebase Console > Project Settings > Service Accounts
   - Click "Generate new private key"
   - Save the JSON file in this directory
   - Update the path in the script to point to your key file

### Usage

1. Update the path to your service account key in the script:
   ```javascript
   const serviceAccount = require('./your-service-account-key.json');
   ```

2. Run the script:
   ```bash
   node add_user_type_field.js
   ```

### What it does

- Fetches all user documents from the `users` collection
- Adds `type: 'user'` to any user document that doesn't already have a `type` field
- Uses batch writes for efficiency
- Provides progress feedback in the console

### After running

Once you've run this script, you can manually set specific users as admins by updating their `type` field to `'admin'` in the Firebase Console or through your application.

## Important Notes

- This script only adds the field if it doesn't already exist
- It's safe to run multiple times
- Make sure to test on a development environment first
- Back up your data before running on production 