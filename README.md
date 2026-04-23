# tevent_app

Flutter app with clean architecture, Firebase email authentication, Firestore user profile, and Riverpod state management.

## Features

- Material 3 app theme with royal blue primary color
- Global Riverpod setup using `ProviderScope`
- Splash flow:
	- Auth check
	- Route to Login or Hoster Home
- Email/password auth:
	- Login
	- Signup
	- Forgot password reset link
- Firestore user document creation on signup (role defaults to `EventHoster`)

## Firebase Setup

### Android (configured)

- Firebase package id is set to `com.Tevent.app`
- `android/app/google-services.json` is already present
- Google services plugin is enabled in Gradle

### iOS (final file required)

1. In Firebase Console, add iOS app with bundle id `com.Tevent.app`
2. Download `GoogleService-Info.plist`
3. Place it at `ios/Runner/GoogleService-Info.plist`
4. Ensure it is added to the Runner target in Xcode

A template file is available at `ios/Runner/GoogleService-Info.plist.example`.

## Firestore Structure

All mobile marketplace data is read from the unified `vendors` collection.
Vendors and Event Planners are differentiated by the `role` field.

### users/{userId}

- `email`
- `name`
- `mobile`
- `role` (always `EventHoster` for mobile users)
- `profilepic` (optional)
- `createdAt`

### vendors/{vendorId}

- `role` (`Vendor` or `EventPlanner`)
- `userId`
- `businessName`
- `packageName` (optional)
- `category`
- `services` (array, optional)
- `location`
- `description`
- `serviceDetails` (optional)
- `pricing`
- `rating`
- `ratingCount`
- `ratingTotal` (optional)
- `images` (array)
- `image` (legacy single image, optional)
- `isActive`
- `createdAt`
- Legacy/optional: `name`, `serviceType`, `priceRange`, `experience`

### hosts/{userId}

- `userId`
- `name`
- `organization` (optional)
- `createdAt`

### requests/{requestId}

- `userId`
- `vendorId`
- `vendorRole` (`Vendor` or `EventPlanner`)
- `vendorName`
- `vendorPhone`
- `userName`
- `location`
- `eventDate`
- `message`
- `status` (`pending`, `available`, `not_available`, `expired`)
- `createdAt`
- `expiryTime`
- `responseMessage` (optional)
- `respondedAt` (optional)

### subscriptions/{userId}

- `role` (`Vendor` or `EventPlanner`)
- `totalRequestsAllowed`
- `requestsUsed`
- `isActive`
- `planName`
- `startDate`
- `endDate`

### planner/{userId}/packages (legacy/admin)

- `packageId`
- `packageName`
- `businessName`
- `location`
- `description`
- `serviceDetails`
- `services`
- `pricing`
- `images`
- `createdAt`
- `isActive`

## Run

```bash
flutter pub get
flutter run
```
