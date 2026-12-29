# Tevent App

Tevent is a multi-role Flutter marketplace for event services, connecting Event Hosts with Vendors and Event Planners.

- **Live Website:** [https://www.tevent.in/](https://www.tevent.in/)
- **Backend API (Collaboration):** [`backend/`](./backend/) — sourced from [DeveloperPixel/tevent_backend](https://github.com/DeveloperPixel/tevent_backend)

The app includes authentication, role-based onboarding, service discovery, lead/request workflows, chat-style request details, notifications, and subscription gating.

## Table of Contents

- [Overview](#overview)
- [Core Capabilities](#core-capabilities)
- [Tech Stack](#tech-stack)
- [Project Structure](#project-structure)
- [Getting Started](#getting-started)
- [Configuration](#configuration)
- [Firestore Data Model (High-Level)](#firestore-data-model-high-level)
- [Scripts and Cloud Functions](#scripts-and-cloud-functions)
- [Backend (Web / API)](#backend-web--api)
- [Testing](#testing)
- [Troubleshooting](#troubleshooting)
- [Security Notes](#security-notes)

## Overview

Tevent supports three user roles:

- EventHoster: discovers providers and creates service requests.
- Vendor: receives and responds to incoming host requests.
- EventPlanner: manages planner profile/packages and receives relevant requests.

The app uses Firebase Authentication and Firestore as its primary backend, with Riverpod for state management and feature-first Flutter modules.

## Core Capabilities

- Email/password authentication with verification flow.
- Intro slider and splash routing pipeline.
- Multi-role routing and role-aware dashboard experiences.
- Vendor and planner onboarding/profile management.
- Search, filters, and location-aware provider discovery.
- Request creation and request lifecycle handling.
- In-app notification inbox + push notification integration.
- Subscription status checks and upgrade flow.
- English and Hindi localization support.

## Tech Stack

- Flutter (Material 3)
- Dart
- Firebase Auth
- Cloud Firestore
- Firebase Cloud Messaging
- Firebase Cloud Functions (Node.js)
- Riverpod
- Shared Preferences
- Cloudinary (media upload)

## Project Structure

```text
lib/
	core/          # constants, theme, localization, utils
	features/      # auth, hoster, requests, role_selection, notifications, subscription, splash, onboarding
	shared/        # cross-feature services, providers, screens, widgets
functions/       # Firebase Cloud Functions
scripts/         # schema migration and config scripts
test/            # widget/unit tests
backend/         # Django REST API backend for web/platform (see backend/README.md)
```

## Getting Started

### Prerequisites

- Flutter SDK (stable)
- Dart SDK (as required by Flutter)
- Android Studio or VS Code with Flutter tooling
- Firebase project configured for Android (and iOS if needed)

### Install Dependencies

```bash
flutter pub get
```

### Run the App

```bash
flutter run
```

### Build APK (Release)

```bash
flutter build apk --release
```

## Configuration

### Firebase

- Android package name: `com.Tevent.app`
- Place Android Firebase config at:
	- `android/app/google-services.json`
- For iOS:
	- Add app in Firebase Console
	- Download `GoogleService-Info.plist`
	- Place it at `ios/Runner/GoogleService-Info.plist`

### App Secrets and Local Credentials

Do not commit local secret/config files. This repository ignores sensitive files such as:

- `android/key.properties`
- `android/upload-keystore.jks`
- `android/app/upload-keystore.jks`
- `android/app/google-services.json`
- `android/app/src/main/assets/adi-registration.properties`

### Optional Integrations

- Cloudinary config is used for profile/service image upload.
- Ensure all required API keys and presets are configured before onboarding uploads.

## Firestore Data Model (High-Level)

Main collections used by the app:

- `users`
- `vendors`
- `planner`
- `requests`
- `subscriptions`
- `notifications`

Typical usage:

- `users` stores account-level profile and role metadata.
- `vendors` and `planner` store service provider profiles and listing details.
- `requests` manages host-provider interaction lifecycle.
- `subscriptions` manages lead limits and access gating.
- `notifications` powers in-app inbox and push triggers.

## Scripts and Cloud Functions

### Firestore Migration Script

From the scripts directory:

```bash
cd scripts
npm install
npm run migrate:dry-run
npm run migrate:commit
```

### Firebase Functions

Functions source is in `functions/` and includes notification fan-out logic for new notification documents.

To deploy (from project root):

```bash
firebase deploy --only functions
```

## Backend (Web / API)

The Django REST Framework backend powering the Tevent web platform ([tevent.in](https://www.tevent.in/)) lives in [`backend/`](./backend/) (collaboration contribution from [DeveloperPixel/tevent_backend](https://github.com/DeveloperPixel/tevent_backend)).

Key backend features:

- Firebase-based user authentication (`backend/accounts/`)
- Subscription plans & coupons (`backend/plans/`)
- Razorpay payment integration & subscription tracking (`backend/subscriptions/`, `backend/payments/`)
- Swagger/OpenAPI documentation & deployment configs (`Dockerfile`, `render.yaml`)

See [`backend/README.md`](./backend/README.md) for setup and deployment instructions.

> **Security note:** Local Firebase service account credentials (`google-services.json`) and Razorpay keys were excluded/sanitized when adding `backend/` to this repository. Copy `backend/env.example` to `backend/.env` and supply your own credentials locally.

## Testing

Run tests:

```bash
flutter test
```

## Troubleshooting

- If login/signup fails unexpectedly, verify Firebase Auth providers are enabled.
- If push notifications do not appear, confirm FCM token registration and notification permissions.
- If release build signing fails, verify local keystore paths in `android/key.properties`.
- If provider lists are empty, validate Firestore security rules and collection document shape.

## Security Notes

- Never commit private keys, service account files, or local signing credentials.
- Rotate exposed credentials immediately if they were ever committed.
- Prefer environment-specific secure secret management for CI/CD.
