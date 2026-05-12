// Reliability tests for cross-device profile sync.
//
// Scenarios covered:
//  1. Fresh device — Firestore data loads when local cache is empty
//  2. Stale local cache — Firestore overrides older local values on load
//  3. Firestore offline — falls back to local cache without crashing
//  4. Registration — profile is written to Firestore after sign-up
//  5. Registration survives Firestore failure — account created, user navigates home
//  6. Profile edit — updates are written to Firestore
//  7. Profile edit with Firestore failure — local save succeeds, distinct snackbar shown
//  8. New-device load — profile data visible without prior local cache

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_tracker/models/user_profile.dart';
import 'package:study_tracker/screens/profile_screen.dart';
import 'package:study_tracker/screens/register_screen.dart';
import 'package:study_tracker/services/auth_service.dart';
import 'package:study_tracker/services/user_profile_service.dart';
import 'package:study_tracker/utils/app_routes.dart';
import 'package:study_tracker/utils/app_theme.dart';

// ── test doubles ──────────────────────────────────────────────────────────────

// ignore: must_be_immutable
class _OfflineFirestore extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      throw Exception('network unreachable');
}

class _FailingProfileService extends UserProfileService {
  _FailingProfileService() : super(firestore: FakeFirebaseFirestore());
  @override
  Future<void> saveProfile(UserProfile profile) =>
      Future.error(Exception('network error'));
}

// ── helpers ───────────────────────────────────────────────────────────────────

const _uid = 'uid1';

AuthService _auth({
  String displayName = 'Alice',
  String email = 'alice@test.com',
}) =>
    AuthService(
        auth: MockFirebaseAuth(
            signedIn: true,
            mockUser:
                MockUser(uid: _uid, displayName: displayName, email: email)));

Widget _wrapProfile(ProfileScreen screen,
        {Map<String, WidgetBuilder>? routes}) =>
    MaterialApp(
        theme: AppTheme.lightTheme,
        home: screen,
        routes: routes ?? {});

Widget _wrapRegister(RegisterScreen screen) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: screen,
      routes: {
        AppRoutes.home: (_) => const Scaffold(body: Text('Home')),
        AppRoutes.onboarding: (_) => const Scaffold(body: Text('OnboardingPage')),
      },
    );

/// Seeds a [UserProfile] into a fresh FakeFirebaseFirestore and returns the
/// service backed by that same instance.
Future<UserProfileService> _seededService(UserProfile profile) async {
  final db = FakeFirebaseFirestore();
  final svc = UserProfileService(firestore: db);
  await svc.saveProfile(profile);
  return svc;
}

UserProfile _remoteProfile({
  String studentId = '98765432101',
  String gender = 'Male',
  String grade = 'Year 3',
}) =>
    UserProfile(
      uid: _uid,
      displayName: 'Alice',
      studentId: studentId,
      gender: gender,
      grade: grade,
      email: 'alice@test.com',
    );

/// Fills every field of the registration form with valid data.
Future<void> _fillRegisterForm(WidgetTester t) async {
  await t.enterText(find.byKey(const Key('name_field')), 'Alice Smith');
  await t.enterText(find.byKey(const Key('student_id_field')), '12345678901');
  await t.tap(find.byKey(const Key('gender_field')));
  await t.pumpAndSettle();
  await t.tap(find.text('Female').last);
  await t.pumpAndSettle();
  await t.enterText(find.byKey(const Key('grade_field')), 'Year 1');
  await t.enterText(find.byKey(const Key('email_field')), 'alice@test.com');
  await t.enterText(find.byKey(const Key('password_field')), 'password123');
  await t.enterText(
      find.byKey(const Key('confirm_password_field')), 'password123');
}

/// Opens the edit profile dialog and changes student ID, gender, and grade.
Future<void> _editProfileFields(WidgetTester t,
    {String studentId = '11111111111',
    String gender = 'Male',
    String grade = 'Year 4'}) async {
  await t.tap(find.byKey(const Key('edit_profile_button')));
  await t.pumpAndSettle();

  // Clear and re-enter student ID
  final idField = find.byKey(const Key('edit_student_id_field'));
  await t.tap(idField);
  await t.enterText(idField, studentId);

  // Change gender via dropdown
  await t.tap(find.byType(DropdownButtonFormField<String>));
  await t.pumpAndSettle();
  await t.tap(find.text(gender).last);
  await t.pumpAndSettle();

  // Clear and re-enter grade
  final gradeField = find.byKey(const Key('edit_grade_field'));
  await t.tap(gradeField);
  await t.enterText(gradeField, grade);

  await t.tap(find.text('Save'));
  await t.pumpAndSettle();
}

void useTallScreen(WidgetTester t) {
  t.view.physicalSize = const Size(800, 1400);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
}

// ── tests ─────────────────────────────────────────────────────────────────────

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // ── 1. Fresh device: Firestore data loads when local cache is empty ────────
  group('Scenario 1 – fresh device load', () {
    testWidgets('shows Firestore profile values when local cache is empty',
        (t) async {
      final svc = await _seededService(
          _remoteProfile(studentId: '98765432101', gender: 'Male', grade: 'Year 3'));

      await t.pumpWidget(_wrapProfile(
          ProfileScreen(authService: _auth(), userProfileService: svc)));
      await t.pumpAndSettle();

      expect(find.text('98765432101'), findsOneWidget);
      expect(find.text('Male'), findsOneWidget);
      expect(find.text('Year 3'), findsOneWidget);
    });

    testWidgets('no "Not set" placeholders after Firestore data arrives',
        (t) async {
      final svc = await _seededService(_remoteProfile());
      await t.pumpWidget(_wrapProfile(
          ProfileScreen(authService: _auth(), userProfileService: svc)));
      await t.pumpAndSettle();

      expect(find.text('Not set'), findsNothing);
    });
  });

  // ── 2. Stale local cache overridden by Firestore ──────────────────────────
  group('Scenario 2 – stale local cache override', () {
    testWidgets('Firestore values replace outdated local values', (t) async {
      SharedPreferences.setMockInitialValues({
        'student_id': '00000000000',
        'gender': 'Non-binary',
        'grade': 'Year 0',
      });
      final svc = await _seededService(
          _remoteProfile(studentId: '98765432101', gender: 'Male', grade: 'Year 3'));

      await t.pumpWidget(_wrapProfile(
          ProfileScreen(authService: _auth(), userProfileService: svc)));
      await t.pumpAndSettle();

      expect(find.text('98765432101'), findsOneWidget);
      expect(find.text('Male'), findsOneWidget);
      expect(find.text('Year 3'), findsOneWidget);
      expect(find.text('00000000000'), findsNothing);
      expect(find.text('Non-binary'), findsNothing);
      expect(find.text('Year 0'), findsNothing);
    });
  });

  // ── 3. Firestore offline – falls back to local cache ─────────────────────
  group('Scenario 3 – Firestore offline', () {
    testWidgets('displays local cache when Firestore is unreachable',
        (t) async {
      SharedPreferences.setMockInitialValues({
        'student_id': '12345678901',
        'gender': 'Female',
        'grade': 'Year 2',
      });
      final offlineSvc = UserProfileService(firestore: _OfflineFirestore());

      await t.pumpWidget(_wrapProfile(
          ProfileScreen(authService: _auth(), userProfileService: offlineSvc)));
      await t.pumpAndSettle();

      expect(find.text('12345678901'), findsOneWidget);
      expect(find.text('Female'), findsOneWidget);
      expect(find.text('Year 2'), findsOneWidget);
    });

    testWidgets('screen remains fully usable when Firestore is unreachable',
        (t) async {
      final offlineSvc = UserProfileService(firestore: _OfflineFirestore());
      await t.pumpWidget(_wrapProfile(
          ProfileScreen(authService: _auth(), userProfileService: offlineSvc)));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('edit_profile_button')), findsOneWidget);
      expect(find.byKey(const Key('daily_goal_tile')), findsOneWidget);
    });
  });

  // ── 4. Registration writes profile to Firestore ───────────────────────────
  group('Scenario 4 – registration persists to Firestore', () {
    testWidgets(
        'profile data appears on new device after registration sync',
        (t) async {
      final svc = UserProfileService(firestore: FakeFirebaseFirestore());
      // Share the same AuthService so Device B uses the UID that was assigned
      // during registration. MockFirebaseAuth.createUserWithEmailAndPassword
      // generates a random UUID (ignoring the preset mockUser), so the UID is
      // only predictable when the same MockFirebaseAuth instance is reused.
      final sharedAuth = AuthService(
        auth: MockFirebaseAuth(
            mockUser: MockUser(uid: _uid, email: 'alice@test.com')),
      );

      // ── Device A: register ────────────────────────────────────────────────
      await t.pumpWidget(_wrapRegister(RegisterScreen(
        authService: sharedAuth,
        userProfileService: svc,
      )));
      await t.pumpAndSettle();
      await _fillRegisterForm(t);
      await t.ensureVisible(find.byKey(const Key('register_button')));
      await t.tap(find.byKey(const Key('register_button')));
      await t.pumpAndSettle();

      expect(find.text('OnboardingPage'), findsOneWidget);

      // After registration, sharedAuth.currentUser is set to the user
      // created by createUserWithEmailAndPassword (random UID).
      final registeredUid = sharedAuth.currentUser?.uid;
      expect(registeredUid, isNotNull, reason: 'must be signed in after registration');

      // Flush the fire-and-forget saveProfile microtask chain.
      // FakeFirebaseFirestore.set completes in microtasks; each pump()
      // advances one step of the chain.
      await t.pump();
      await t.pump();
      await t.pump();

      // Verify Firestore has the profile using the registered UID.
      final savedProfile = await t.runAsync(() => svc.getProfile(registeredUid!));
      expect(savedProfile?.studentId, '12345678901',
          reason: 'profile must be in Firestore after fire-and-forget drains');

      // ── Device B: open profile with empty local cache ─────────────────────
      // Uses the SAME service (same in-memory Firestore) to simulate sync.
      // Uses the SAME authService so currentUser.uid matches the saved profile.
      // UniqueKey forces a full widget-tree replacement: without it, pumpWidget
      // reconciles the two MaterialApp instances, keeping the Navigator's old
      // "Home" route on top and never showing ProfileScreen.
      SharedPreferences.setMockInitialValues({});
      await t.pumpWidget(MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.lightTheme,
        home: ProfileScreen(authService: sharedAuth, userProfileService: svc),
      ));
      await t.pumpAndSettle();

      expect(find.text('12345678901'), findsOneWidget);
      expect(find.text('Female'), findsOneWidget);
      expect(find.text('Year 1'), findsOneWidget);
    });
  });

  // ── 5. Registration survives Firestore failure ────────────────────────────
  group('Scenario 5 – registration survives Firestore failure', () {
    testWidgets('navigates to home even when Firestore save throws', (t) async {
      await t.pumpWidget(_wrapRegister(RegisterScreen(
        authService: AuthService(
            auth: MockFirebaseAuth(
                mockUser: MockUser(uid: _uid, email: 'alice@test.com'))),
        userProfileService: _FailingProfileService(),
      )));
      await t.pumpAndSettle();
      await _fillRegisterForm(t);
      await t.ensureVisible(find.byKey(const Key('register_button')));
      await t.tap(find.byKey(const Key('register_button')));
      await t.pumpAndSettle();

      // Must reach onboarding — Firestore failure must NOT block registration.
      expect(find.text('OnboardingPage'), findsOneWidget);
    });

    testWidgets('no error banner shown when only Firestore save fails',
        (t) async {
      await t.pumpWidget(_wrapRegister(RegisterScreen(
        authService: AuthService(
            auth: MockFirebaseAuth(
                mockUser: MockUser(uid: _uid, email: 'alice@test.com'))),
        userProfileService: _FailingProfileService(),
      )));
      await t.pumpAndSettle();
      await _fillRegisterForm(t);
      await t.ensureVisible(find.byKey(const Key('register_button')));
      await t.tap(find.byKey(const Key('register_button')));
      await t.pumpAndSettle();

      expect(find.textContaining('Failed'), findsNothing);
      expect(find.textContaining('network error'), findsNothing);
    });
  });

  // ── 6. Profile edit syncs to Firestore ───────────────────────────────────
  group('Scenario 6 – profile edit syncs to Firestore', () {
    testWidgets('Firestore document is updated after saving the edit form',
        (t) async {
      useTallScreen(t);
      SharedPreferences.setMockInitialValues({
        'student_id': '12345678901',
        'gender': 'Female',
        'grade': 'Year 2',
      });
      final db = FakeFirebaseFirestore();
      final svc = UserProfileService(firestore: db);

      await t.pumpWidget(_wrapProfile(
          ProfileScreen(authService: _auth(), userProfileService: svc)));
      await t.pumpAndSettle();

      await _editProfileFields(t,
          studentId: '11111111111', gender: 'Male', grade: 'Year 4');

      final doc = await db.collection('users').doc(_uid).get();
      expect(doc.exists, true);
      expect(doc['studentId'], '11111111111');
      expect(doc['grade'], 'Year 4');
      expect(doc['gender'], 'Male');
    });

    testWidgets('profile screen reflects updated values after saving',
        (t) async {
      useTallScreen(t);
      SharedPreferences.setMockInitialValues({
        'student_id': '12345678901',
        'gender': 'Female',
        'grade': 'Year 2',
      });

      await t.pumpWidget(_wrapProfile(ProfileScreen(
        authService: _auth(),
        userProfileService: UserProfileService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();

      await _editProfileFields(t,
          studentId: '11111111111', gender: 'Male', grade: 'Year 4');

      expect(find.text('11111111111'), findsOneWidget);
      expect(find.text('Year 4'), findsOneWidget);
      expect(find.text('Male'), findsOneWidget);
    });
  });

  // ── 7. Profile edit Firestore failure – local save still succeeds ─────────
  group('Scenario 7 – profile edit survives Firestore failure', () {
    testWidgets(
        'dialog closes and local values are updated despite Firestore error',
        (t) async {
      useTallScreen(t);
      SharedPreferences.setMockInitialValues({
        'student_id': '12345678901',
        'gender': 'Female',
        'grade': 'Year 2',
      });

      await t.pumpWidget(_wrapProfile(ProfileScreen(
        authService: _auth(),
        userProfileService: _FailingProfileService(),
      )));
      await t.pumpAndSettle();

      await _editProfileFields(t,
          studentId: '11111111111', gender: 'Male', grade: 'Year 4');

      // Dialog must be closed
      expect(find.text('Edit Profile'), findsNothing);
      // Updated values appear in the detail card
      expect(find.text('11111111111'), findsOneWidget);
      expect(find.text('Year 4'), findsOneWidget);
    });

    testWidgets('shows sync-failed snackbar when Firestore save throws',
        (t) async {
      useTallScreen(t);
      SharedPreferences.setMockInitialValues({
        'student_id': '12345678901',
        'gender': 'Female',
        'grade': 'Year 2',
      });

      await t.pumpWidget(_wrapProfile(ProfileScreen(
        authService: _auth(),
        userProfileService: _FailingProfileService(),
      )));
      await t.pumpAndSettle();

      await _editProfileFields(t,
          studentId: '11111111111', gender: 'Male', grade: 'Year 4');

      expect(find.textContaining('Sync failed'), findsOneWidget);
    });
  });

  // ── 8. New-device load reflects a profile edited on another device ────────
  group('Scenario 8 – cross-device edit visibility', () {
    testWidgets('opening app on new device shows profile edited elsewhere',
        (t) async {
      final svc = await _seededService(_remoteProfile(
        studentId: '55555555555',
        gender: 'Non-binary',
        grade: "Master's Year 1",
      ));

      // Device B: empty local cache (fresh install)
      SharedPreferences.setMockInitialValues({});

      await t.pumpWidget(_wrapProfile(
          ProfileScreen(authService: _auth(), userProfileService: svc)));
      await t.pumpAndSettle();

      expect(find.text('55555555555'), findsOneWidget);
      expect(find.text('Non-binary'), findsOneWidget);
      expect(find.text("Master's Year 1"), findsOneWidget);
    });
  });
}
