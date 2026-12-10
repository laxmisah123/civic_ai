# CivicAI

CivicAI is a responsive Flutter app for reporting civic issues in Nepal. It
supports camera/gallery photos, Gemini image analysis, GPS tagging, anonymous
Firebase sign-in, report history/status, and a Google Maps issue view.

## Run on a phone or laptop

Install Flutter 3.47+ and run:

```sh
flutter pub get
flutter run -d <device>
```

For laptop use, run the web target in Chrome:

```sh
flutter run -d chrome
```

The app shell and saved report drafts work offline after the first launch.
Offline reports stay in local storage and sync when a supported app target
regains connectivity. Gemini analysis, Firebase submission, and live map tiles
require internet. A native desktop build can run the local app, but cloud
features are enabled only on Android, iOS, and web.

## Firebase setup

1. Create your own Firebase project and register Android, iOS, and/or web apps.
2. Enable **Anonymous** in Authentication > Sign-in method.
3. Create a Cloud Firestore database and a Storage bucket.
4. Enable Firebase AI Logic and the Gemini Developer API in the Firebase
   Console.
5. Apply `firestore.rules` and `storage.rules`. The `publicReports` collection
   contains only map-safe issue details; full reports and photos stay
   user-scoped. Status changes should be made by a trusted administrator
   backend, not by the citizen app.
6. For mobile, run `flutterfire configure` to add the native Firebase app
   configuration. For web builds, copy `firebase.env.example.json` to the
   ignored `firebase.env.json` and fill it with the client app values shown in
   Firebase project settings. These are Firebase client configuration values,
   not server credentials; do not put service-account keys in the app.

Example web run after configuration:

```sh
flutter run -d chrome \
  --dart-define-from-file=firebase.env.json \
  --dart-define=GOOGLE_MAPS_CONFIGURED=true
```

The app does not contain project IDs, Firebase keys, or a Gemini API key.
Firebase AI Logic routes Gemini requests through Firebase; do not add a direct
Gemini API key to the Flutter client.

## Google Maps setup

Enable the Maps SDK for Android/iOS and Maps JavaScript API for web in your
Google Cloud project. Create separate restricted keys for each platform:

- Android: add `GOOGLE_MAPS_API_KEY=...` to the ignored
  `android/local.properties`.
- iOS: create the ignored `ios/Flutter/GoogleMaps.xcconfig` containing
  `GOOGLE_MAPS_API_KEY=...`.
- Web: add Google's Maps JavaScript API script to `web/index.html` using your
  restricted web key.

The map stays in setup mode until `GOOGLE_MAPS_CONFIGURED=true` is passed as a
Dart define. Never commit an unrestricted Maps key.

## Offline behavior

Report drafts (including the selected image and GPS coordinates) are stored
locally with Hive. When network connectivity returns, queued reports are sent
to Firebase and removed from the local queue only after the Firestore batch is
committed. AI analysis and Google Maps are cloud services and cannot operate
without a network connection. Web offline support starts after the app has
been loaded once and the browser has cached its Flutter app shell.

## Host the web app

`firebase.json` is prepared for Firebase Hosting. After setting up Firebase
and installing the Firebase CLI:

```sh
flutter build web --pwa-strategy=offline-first \
  --dart-define-from-file=firebase.env.json \
  --dart-define=GOOGLE_MAPS_CONFIGURED=true
firebase login
firebase use --add
firebase deploy --only hosting,firestore:rules,storage
```

The hosting project and domain must belong to your Firebase account; this
repository does not contain hosting credentials or a Firebase project ID.

## Google Play release

Before creating a Play Store release, choose a globally unique Android
`applicationId` in `android/app/build.gradle.kts`, configure your own release
signing key, then build:

```sh
flutter build appbundle --release \
  --dart-define-from-file=firebase.env.json \
  --dart-define=GOOGLE_MAPS_CONFIGURED=true
```

The generated starter app ID and debug signing configuration are not suitable
for Play Store publication. Uploading requires your Google Play Console
developer account, app listing, signing setup, and privacy/disclosure review.
Publishing to other stores similarly requires the relevant developer account.

## Local quality checks

```sh
flutter analyze
flutter test
```

Google Antigravity is an optional development environment, not an SDK or
service that should be embedded in the CivicAI app. The runtime AI integration
is Firebase AI Logic with Gemini.
