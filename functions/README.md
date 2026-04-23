# Tevent Cloud Functions

This function sends Firebase Cloud Messaging (FCM) push notifications whenever a new document is created in `notifications/{notificationId}`.

## Behavior

- Trigger: Firestore document create at `notifications/{notificationId}`
- Reads `notifications.userId`
- Reads target user tokens from `users/{userId}.fcmTokens`
- Sends push with sound and high priority
- Includes `requestId` and `type` in `data` payload for app deep-linking
- Removes invalid FCM tokens from user document automatically

## Setup

1. Install Firebase CLI globally: `npm i -g firebase-tools`
2. Login: `firebase login`
3. In this folder run: `npm install`
4. Ensure your Firebase project is selected: `firebase use <project-id>`
5. Deploy: `npm run deploy`

## Required Firestore fields

In `notifications` documents:

- `userId` (required)
- `title` (optional)
- `message` (optional)
- `requestId` (optional)
- `type` (optional)

In `users/{uid}` documents:

- `fcmTokens: string[]`
