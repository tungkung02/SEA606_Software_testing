import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_tracker/screens/profile_screen.dart';
import 'package:study_tracker/services/auth_service.dart';
import 'package:study_tracker/services/user_profile_service.dart';
import 'package:study_tracker/utils/app_routes.dart';
import 'package:study_tracker/utils/app_theme.dart';

// ── test doubles ─────────────────────────────────────────────────────────────

class _FailingUpdateAuthService extends AuthService {
  _FailingUpdateAuthService()
      : super(
            auth: MockFirebaseAuth(
                signedIn: true,
                mockUser: MockUser(
                    uid: 'uid1',
                    displayName: 'Alice',
                    email: 'alice@test.com')));

  @override
  Future<void> updateDisplayName(String name) async =>
      throw Exception('Auth update failed');
}

// ── helpers ───────────────────────────────────────────────────────────────────

Widget _wrap(Widget child, {Map<String, WidgetBuilder>? routes}) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
      routes: routes ?? {},
    );

AuthService _auth({
  String displayName = 'Alice',
  String email = 'alice@test.com',
}) =>
    AuthService(
        auth: MockFirebaseAuth(
            signedIn: true,
            mockUser:
                MockUser(uid: 'uid1', displayName: displayName, email: email)));

UserProfileService _profileService() =>
    UserProfileService(firestore: FakeFirebaseFirestore());

// ── tests ─────────────────────────────────────────────────────────────────────

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({
        'student_id': '12345678901',
        'gender': 'Female',
        'grade': 'Year 2',
        'daily_goal_minutes': 60,
      }));

  // ── Goal picker ───────────────────────────────────────────────────────────
  group('ProfileScreen – goal picker', () {
    // The sheet contains 6 ListTiles which overflow the default 800×600 test
    // viewport. Use a taller surface so the sheet can fully render.
    void useTallScreen(WidgetTester t) {
      t.view.physicalSize = const Size(800, 1400);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
    }

    testWidgets('tapping daily_goal_tile opens the picker sheet', (t) async {
      useTallScreen(t);
      await t.pumpWidget(_wrap(ProfileScreen(authService: _auth(), userProfileService: _profileService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('daily_goal_tile')));
      await t.pumpAndSettle();
      expect(find.text('Daily Study Goal'), findsWidgets);
    });

    testWidgets('picker sheet shows all six duration options', (t) async {
      useTallScreen(t);
      await t.pumpWidget(_wrap(ProfileScreen(authService: _auth(), userProfileService: _profileService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('daily_goal_tile')));
      await t.pumpAndSettle();
      expect(find.text('30m'), findsOneWidget);
      expect(find.text('2h'), findsOneWidget);
      expect(find.text('4h'), findsOneWidget);
    });

    testWidgets('selecting a goal closes the sheet and updates the tile label',
        (t) async {
      useTallScreen(t);
      await t.pumpWidget(_wrap(ProfileScreen(authService: _auth(), userProfileService: _profileService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('daily_goal_tile')));
      await t.pumpAndSettle();
      await t.tap(find.text('2h'));
      await t.pumpAndSettle();
      // Sheet is dismissed; the tile trailing now shows the new goal.
      expect(find.text('2h'), findsWidgets);
    });
  });

  // ── Sign out ──────────────────────────────────────────────────────────────
  group('ProfileScreen – sign out', () {
    void useTallScreen(WidgetTester t) {
      t.view.physicalSize = const Size(800, 1400);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
    }

    testWidgets('successful sign out navigates to login route', (t) async {
      useTallScreen(t);
      await t.pumpWidget(_wrap(
        ProfileScreen(authService: _auth(), userProfileService: _profileService()),
        routes: {
          AppRoutes.login: (_) => const Scaffold(body: Text('LoginPage'))
        },
      ));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('sign_out_tile')));
      await t.pumpAndSettle();
      expect(find.text('LoginPage'), findsOneWidget);
    });

    testWidgets('sign out failure shows error snackbar', (t) async {
      useTallScreen(t);
      final mockAuth = MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(uid: 'uid1', email: 'alice@test.com'));
      whenCalling(Invocation.method(#signOut, [null]))
          .on(mockAuth)
          .thenThrow(Exception('sign-out failed'));
      await t.pumpWidget(
          _wrap(ProfileScreen(
              authService: AuthService(auth: mockAuth),
              userProfileService: _profileService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('sign_out_tile')));
      await t.pumpAndSettle();
      expect(find.text('Failed to sign out'), findsOneWidget);
    });
  });

  // ── Edit profile ──────────────────────────────────────────────────────────
  group('ProfileScreen – edit profile', () {
    testWidgets('tapping edit button opens the bottom sheet with fields',
        (t) async {
      await t.pumpWidget(_wrap(ProfileScreen(authService: _auth(), userProfileService: _profileService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('edit_profile_button')));
      await t.pumpAndSettle();
      expect(find.text('Edit Profile'), findsOneWidget);
      // Labels appear in both the detail card and the form — use findsWidgets.
      expect(find.text('Full Name'), findsWidgets);
      expect(find.text('Student ID'), findsWidgets);
      expect(find.text('Grade / Level'), findsWidgets);
      expect(find.text('Email'), findsWidgets);
    });

    testWidgets('cancel button closes the sheet', (t) async {
      await t.pumpWidget(_wrap(ProfileScreen(authService: _auth(), userProfileService: _profileService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('edit_profile_button')));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(find.text('Edit Profile'), findsNothing);
    });

    testWidgets('empty name shows validation error', (t) async {
      await t
          .pumpWidget(_wrap(ProfileScreen(authService: _auth(displayName: ''), userProfileService: _profileService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('edit_profile_button')));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pump();
      expect(find.text('Please enter your name'), findsOneWidget);
    });

    testWidgets('one-character name shows minimum-length validation error',
        (t) async {
      await t
          .pumpWidget(_wrap(ProfileScreen(authService: _auth(displayName: 'A'), userProfileService: _profileService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('edit_profile_button')));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pump();
      expect(find.text('Name must be at least 2 characters'), findsOneWidget);
    });

    testWidgets('empty student ID shows validation error', (t) async {
      SharedPreferences.setMockInitialValues({
        'gender': 'Female',
        'grade': 'Year 2',
        'daily_goal_minutes': 60,
      });
      await t.pumpWidget(_wrap(ProfileScreen(authService: _auth(), userProfileService: _profileService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('edit_profile_button')));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pump();
      expect(find.text('Please enter your student ID'), findsOneWidget);
    });

    testWidgets('student ID with wrong digit count shows validation error',
        (t) async {
      SharedPreferences.setMockInitialValues({
        'student_id': '1234',
        'gender': 'Female',
        'grade': 'Year 2',
        'daily_goal_minutes': 60,
      });
      await t.pumpWidget(_wrap(ProfileScreen(authService: _auth(), userProfileService: _profileService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('edit_profile_button')));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pump();
      expect(
          find.text('Student ID must be exactly 11 digits'), findsOneWidget);
    });

    testWidgets('empty grade shows validation error', (t) async {
      SharedPreferences.setMockInitialValues({
        'student_id': '12345678901',
        'gender': 'Female',
        'daily_goal_minutes': 60,
      });
      await t.pumpWidget(_wrap(ProfileScreen(authService: _auth(), userProfileService: _profileService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('edit_profile_button')));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pump();
      expect(
          find.text('Please enter your grade or level'), findsOneWidget);
    });

    testWidgets('valid save shows "Profile updated" snackbar', (t) async {
      await t.pumpWidget(_wrap(ProfileScreen(authService: _auth(), userProfileService: _profileService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('edit_profile_button')));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(find.text('Profile updated'), findsOneWidget);
    });

    testWidgets('tapping form title triggers GestureDetector unfocus', (t) async {
      await t.pumpWidget(_wrap(ProfileScreen(authService: _auth(), userProfileService: _profileService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('edit_profile_button')));
      await t.pumpAndSettle();
      // Focus a text field, then tap the non-interactive title to unfocus
      await t.tap(find.byKey(const Key('edit_name_field')));
      await t.pump();
      await t.tap(find.text('Edit Profile'));
      await t.pump();
      expect(find.text('Edit Profile'), findsOneWidget);
    });

    testWidgets('auth update failure shows error snackbar', (t) async {
      await t.pumpWidget(_wrap(ProfileScreen(
        authService: _FailingUpdateAuthService(),
        userProfileService: _profileService(),
      )));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('edit_profile_button')));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(find.textContaining('Auth update failed'), findsOneWidget);
    });
  });

  // ── Feedback tile navigation ──────────────────────────────────────────────
  group('ProfileScreen – feedback tile', () {
    testWidgets('tapping feedback tile navigates to feedback route', (t) async {
      t.view.physicalSize = const Size(800, 1400);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(_wrap(
        ProfileScreen(authService: _auth(), userProfileService: _profileService()),
        routes: {
          AppRoutes.feedback: (_) =>
              const Scaffold(body: Text('FeedbackPage'))
        },
      ));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('feedback_tile')));
      await t.pumpAndSettle();
      expect(find.text('FeedbackPage'), findsOneWidget);
    });
  });

  // ── Display name from local storage ──────────────────────────────────────
  group('ProfileScreen – display name from local storage', () {
    testWidgets('shows cached display name from local storage on first render', (t) async {
      SharedPreferences.setMockInitialValues({
        'display_name': 'Cached Alice',
        'student_id': '12345678901',
        'gender': 'Female',
        'grade': 'Year 2',
      });

      await t.pumpWidget(_wrap(ProfileScreen(
        authService: _auth(displayName: ''),
        userProfileService: _profileService(),
      )));
      await t.pumpAndSettle();

      // Name appears in the header card — findsWidgets because it also
      // appears in the Full Name detail row.
      expect(find.text('Cached Alice'), findsWidgets);
    });

    testWidgets('edit dialog pre-fills name from local storage not from Firebase Auth',
        (t) async {
      SharedPreferences.setMockInitialValues({
        'display_name': 'Stored Alice',
        'student_id': '12345678901',
        'gender': 'Female',
        'grade': 'Year 2',
      });

      // authService carries a different display name to prove local storage wins.
      await t.pumpWidget(_wrap(ProfileScreen(
        authService: _auth(displayName: 'Auth Alice'),
        userProfileService: _profileService(),
      )));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('edit_profile_button')));
      await t.pumpAndSettle();

      final nameField = t.widget<TextFormField>(
          find.byKey(const Key('edit_name_field')));
      expect(nameField.controller?.text, 'Stored Alice');
    });
  });

  // ── Profile details ───────────────────────────────────────────────────────
  group('ProfileScreen – profile details', () {
    testWidgets('shows actual values when prefs are set', (t) async {
      await t.pumpWidget(_wrap(ProfileScreen(authService: _auth(), userProfileService: _profileService())));
      await t.pumpAndSettle();
      expect(find.text('12345678901'), findsOneWidget);
      expect(find.text('Female'), findsOneWidget);
      expect(find.text('Year 2'), findsOneWidget);
    });

    testWidgets('shows "Not set" placeholders when prefs are empty', (t) async {
      SharedPreferences.setMockInitialValues({});
      await t.pumpWidget(_wrap(ProfileScreen(authService: _auth(), userProfileService: _profileService())));
      await t.pumpAndSettle();
      // Student ID, Gender, and Grade / Level all show "Not set"
      expect(find.text('Not set'), findsNWidgets(3));
    });

    testWidgets('detail card always shows all five field labels', (t) async {
      await t.pumpWidget(_wrap(ProfileScreen(authService: _auth(), userProfileService: _profileService())));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('detail_name')), findsOneWidget);
      expect(find.byKey(const Key('detail_email')), findsOneWidget);
      expect(find.byKey(const Key('detail_student_id')), findsOneWidget);
      expect(find.byKey(const Key('detail_gender')), findsOneWidget);
      expect(find.byKey(const Key('detail_grade')), findsOneWidget);
    });
  });
}
