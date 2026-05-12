# Study Tracker

A cross-platform study session tracking app built with **Flutter** and **Firebase**.

---

## Pages (11 total — exceeds 5-page requirement)

| # | Screen | Route | Description |
|---|--------|-------|-------------|
| 1 | Login | `/login` | Email/Password authentication |
| 2 | Register | `/register` | Create new account |
| 3 | Onboarding | `/onboarding` | First-time goal setup (shown once after registration); sets daily study goal and marks `onboarding_done` |
| 4 | Home / Dashboard | `/home` | Daily progress card, stat tiles (hours, completed, streak), interactive study calendar with green/gray session dots, sessions by selected day |
| 5 | My Sessions | `/sessions` | Personal sessions list with subject filter chips |
| 6 | Add / Edit Session | `/sessions/add` | Create or edit a study session |
| 7 | Session Detail | `/sessions/detail` | View, edit, or delete one session |
| 8 | Community Resources | `/shared-resources` | Shared public data — all users |
| 9 | Profile | `/profile` | Profile details (name, student ID, gender, grade), daily goal, sign out |
| 10 | Feedback | `/feedback` | Submit feedback to the developer |
| 11 | Forgot Password | `/forgot-password` | Send a Firebase password-reset email; two-state UI (input → confirmation) |

---

## Requirements Coverage

| Requirement | Implementation |
|-------------|---------------|
| R1 Auth | Firebase Auth — Email/Password, session persistence, error handling; `_mapAuthError` maps 12 Firebase codes to clean user-facing messages (no raw exception prefixes shown) |
| R2 Navigation | Named routes via `AppRoutes` class, consistent bottom nav (`NavigationBar`) |
| R3 Cross-Platform | Runs on Android and Web (Chrome); `ResponsiveWrapper` in `MaterialApp.builder` centres and constrains the app to 480 px on wide-screen browsers |
| R4 Cloud Data | `study_sessions` (personal) + `shared_resources` (public) + `feedback` (write-only) + `users` (profile sync) collections |
| R4 Local Data | `SharedPreferences` — daily goal (set via Onboarding), student ID, gender, grade (local cache with Firestore sync fallback), `onboarding_done` flag, `pending_display_name` recovery key |
| R4 CRUD | Full CRUD on `study_sessions` and `shared_resources`; create-only on `feedback`; read/write on `users` |
| R5 Tests | Unit tests, Widget tests, Integration tests |

---

## Firebase Setup

1. Create a project at [Firebase Console](https://console.firebase.google.com/)
2. Enable **Authentication** → Email/Password
3. Enable **Firestore Database**
4. Register your app platforms (Android + Web)
5. Run FlutterFire CLI:

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

This generates `lib/firebase_options.dart`. Then update `main.dart`:

```dart
await Firebase.initializeApp(
  options: DefaultFirebaseOptions.currentPlatform,
);
```

6. Deploy Firestore security rules:

```bash
firebase deploy --only firestore:rules
```

---

## Firestore Security Rules Summary

| Collection | Read | Write |
|-----------|------|-------|
| `study_sessions` | Owner only (`userId == auth.uid`) | Owner only |
| `shared_resources` | All authenticated users | Create: any auth user; Update/Delete: author only |
| `feedback` | Submitter only | Any authenticated user (create only) |
| `users` | Owner only (`uid == auth.uid`) | Owner only |

---

## Running the App

```bash
# Install dependencies
flutter pub get

# Run on Android
flutter run -d android

# Run on Web (Chrome)
flutter run -d chrome

# Build for Web
flutter build web

# Build for Android
flutter build apk
```

---

## Running Tests

```bash
# Run ALL unit and widget tests
flutter test

# Run specific test files
flutter test test/study_session_test.dart
flutter test test/shared_resource_test.dart
flutter test test/local_storage_service_test.dart
flutter test test/auth_service_test.dart
flutter test test/session_service_test.dart
flutter test test/shared_resource_service_test.dart
flutter test test/feedback_service_test.dart
flutter test test/user_profile_service_test.dart
flutter test test/app_utils_test.dart
flutter test test/auth_gate_test.dart
flutter test test/login_screen_test.dart
flutter test test/register_screen_test.dart
flutter test test/forgot_password_screen_test.dart
flutter test test/onboarding_screen_test.dart
flutter test test/home_screen_test.dart
flutter test test/add_edit_session_screen_test.dart
flutter test test/sessions_screen_test.dart
flutter test test/session_detail_screen_test.dart
flutter test test/shared_resources_screen_test.dart
flutter test test/feedback_screen_test.dart
flutter test test/profile_screen_test.dart
flutter test test/profile_sync_reliability_test.dart
flutter test test/responsive_wrapper_test.dart

# Run with verbose output
flutter test --reporter expanded

# Run integration tests on Web (Chrome)
# Requires ChromeDriver/WebDriver running on port 4444.
flutter drive -d chrome --driver=test_driver/integration_test.dart --target=integration_test/app_test.dart

# Run integration tests on Android (requires connected device/emulator)
flutter test integration_test/app_test.dart -d <android-device-id>
```

---

## Project Structure

```
lib/
├── main.dart                         # App entry + named routes + AuthGate + ResponsiveWrapper
├── models/
│   ├── study_session.dart            # Personal session model
│   ├── shared_resource.dart          # Shared/public resource model
│   └── user_profile.dart             # User profile model (synced to Firestore)
├── screens/
│   ├── login_screen.dart             # Page 1  — Login
│   ├── register_screen.dart          # Page 2  — Register
│   ├── onboarding_screen.dart        # Page 3  — First-time goal setup
│   ├── home_screen.dart              # Page 4  — Dashboard + study calendar
│   ├── sessions_screen.dart          # Page 5  — My Sessions list
│   ├── add_edit_session_screen.dart  # Page 6  — Add / Edit session form
│   ├── session_detail_screen.dart    # Page 7  — Session detail
│   ├── shared_resources_screen.dart  # Page 8  — Community resources
│   ├── profile_screen.dart           # Page 9  — Profile, preferences & settings
│   ├── feedback_screen.dart          # Page 10 — Send feedback
│   └── forgot_password_screen.dart   # Page 11 — Forgot password (reset email)
├── services/
│   ├── auth_service.dart             # Firebase Auth
│   ├── session_service.dart          # Firestore CRUD — sessions
│   ├── shared_resource_service.dart  # Firestore CRUD — shared resources
│   ├── feedback_service.dart         # Firestore write — feedback
│   ├── user_profile_service.dart     # Firestore read/write — user profiles
│   └── local_storage_service.dart    # SharedPreferences
└── utils/
    ├── app_theme.dart                # Centralized theme (Material 3)
    ├── app_routes.dart               # Named route constants
    └── app_utils.dart                # Shared helpers (AppUtils.formatError)

test/
├── study_session_test.dart           # Unit — session model
├── shared_resource_test.dart         # Unit — shared resource model
├── local_storage_service_test.dart   # Unit — local storage
├── auth_service_test.dart            # Unit — Firebase Auth service
├── session_service_test.dart         # Unit — Firestore CRUD (fake)
├── shared_resource_service_test.dart # Unit — Firestore CRUD (fake)
├── feedback_service_test.dart        # Unit — feedback write (fake)
├── user_profile_service_test.dart    # Unit — user profile sync (fake)
├── app_utils_test.dart               # Unit — AppUtils.formatError
├── auth_gate_test.dart               # Widget — AuthGate routing, onboarding flag & profile sync
├── login_screen_test.dart            # Widget — login UI, validation & error message formatting
├── register_screen_test.dart         # Widget — register UI & validation
├── forgot_password_screen_test.dart  # Widget — forgot password form & two-state flow
├── onboarding_screen_test.dart       # Widget — onboarding goal selection & navigation
├── home_screen_test.dart             # Widget — dashboard, calendar dots & empty-state CTA
├── add_edit_session_screen_test.dart # Widget — session form UI & prefill
├── sessions_screen_test.dart         # Widget — sessions list, filter chips & empty-state CTA
├── session_detail_screen_test.dart   # Widget — session detail view & loading state
├── shared_resources_screen_test.dart # Widget — community resources UI & empty-state CTA
├── feedback_screen_test.dart         # Widget — feedback form UI
├── profile_screen_test.dart          # Widget — profile screen UI
├── profile_sync_reliability_test.dart# Widget — profile Firestore sync edge cases
├── responsive_wrapper_test.dart      # Widget — web vs. mobile layout behaviour
└── widget_test.dart                  # Smoke test — app launches

integration_test/
└── app_test.dart                     # Integration — end-to-end flows (8 groups, 56 tests)
```

---

## Packaging for Submission

```bash
flutter clean
cd ..
zip -r study_tracker_submission.zip study_tracker/ \
  --exclude "*/build/*" \
  --exclude "*/.dart_tool/*" \
  --exclude "*/flutter_export_environment.sh"
```

---

## Libraries Used

| Library | Purpose |
|---------|---------|
| `firebase_core` | Firebase initialization |
| `firebase_auth` | Authentication |
| `cloud_firestore` | Cloud database |
| `shared_preferences` | Local device storage |
| `table_calendar` | Interactive calendar widget on dashboard |
| `intl` | Date formatting |
| `uuid` | Unique ID generation |
| `cupertino_icons` | iOS-style icons |
| `fake_cloud_firestore` | Firestore in-memory fake for unit/widget tests |
| `firebase_auth_mocks` | Auth mock for unit/widget tests |

**Dev dependencies:**

| Library | Purpose |
|---------|---------|
| `flutter_lints` | Static analysis rules |
| `mockito` | Mock generation |
| `build_runner` | Code generation |
| `mock_exceptions` | Exception mocking helpers |

All libraries are open-source and listed in `pubspec.yaml`.

---

## Academic Integrity

All source code was written individually. Open-source libraries are cited above. No credentials or private keys are included in this repository.
