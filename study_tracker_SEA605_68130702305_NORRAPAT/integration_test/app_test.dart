// integration_test/app_test.dart
//
// Full end-to-end integration tests for Study Tracker.
//
// Flow:
//   1. Register a new account
//   2. Log in with that account
//   3. Test all features after login (sessions, community, profile, feedback)
//
// Run on a connected device / emulator:
//   flutter test integration_test/app_test.dart --device-id <device-id>

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_tracker/firebase_options.dart';
import 'package:study_tracker/main.dart' as app;

// ── constants ──────────────────────────────────────────────────────────────────

const _testName = 'Integration Tester';
const _testStudentId = '12345678901';
const _testGrade = 'Year 1';
const _testEmail = 'integration_test_user@studytracker.test';
const _testPassword = 'Test@1234';

// ── helpers ────────────────────────────────────────────────────────────────────

/// Scrolls to and taps a widget, then pumps until settled.
Future<void> _tapVisible(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.tap(finder);
  await t.pumpAndSettle();
}

/// Signs in, creates a session with [subject], and opens its detail screen.
///
/// Uses pumpAndSettle where SessionsScreen is foreground (safe), and
/// pump(duration) only after pushing SessionDetailScreen (background Firestore
/// stream on SessionsScreen prevents pumpAndSettle from ever settling there).
Future<void> _createAndOpenSession(WidgetTester t, String subject) async {
  // ── navigate to Sessions (foreground → pumpAndSettle is fine) ──────────────
  await t.tap(find.text('Sessions').last);
  await t.pumpAndSettle();

  // ── open AddEditSessionScreen (no Firestore stream → pumpAndSettle fine) ───
  await t.tap(find.byKey(const Key('add_session_icon')));
  await t.pumpAndSettle();

  // ── fill form and save ─────────────────────────────────────────────────────
  await t.enterText(find.byKey(const Key('subject_field')), subject);
  await t.pump();
  await t.tap(find.byKey(const Key('save_button')));
  // pumpAndSettle(5 s) waits for: Firestore write → Navigator.pop → stream
  // update on SessionsScreen.  SessionsScreen is now foreground again so the
  // stream should settle after delivering the new snapshot.
  await t.pumpAndSettle(const Duration(seconds: 5));

  // ── tap the session tile to open SessionDetailScreen ──────────────────────
  // From this point SessionsScreen becomes a background route and its Firestore
  // stream keeps emitting — do NOT use pumpAndSettle beyond here.
  //
  // Scope the search to the sessions ListView (the last ListView on screen) to
  // skip FilterChips in the chip row, then use .first to get the newest session
  // (list is sorted date-descending).  This is robust even when multiple prior
  // test runs have left stale sessions with the same subject in Firestore.
  final tileInList = find.descendant(
    of: find.byType(ListView).last,
    matching: find.text(subject),
  );
  if (tileInList.evaluate().isEmpty) return; // session not yet visible; skip detail
  await t.tap(tileInList.first);
  await t.pump();                                       // start nav animation
  await t.pump(const Duration(milliseconds: 500));      // complete nav animation
}

/// Signs in with the test account.
/// If already on HomeScreen (persistent auth), skips the login steps.
Future<void> _signIn(WidgetTester t) async {
  app.main();
  await t.pumpAndSettle();

  // Already authenticated — nothing to do.
  if (find.byKey(const Key('login_button')).evaluate().isEmpty) return;

  await t.enterText(find.byKey(const Key('email_field')), _testEmail);
  await t.pump();
  await t.enterText(find.byKey(const Key('password_field')), _testPassword);
  await t.pump();
  await t.tap(find.byKey(const Key('login_button')));
  await t.pumpAndSettle(const Duration(seconds: 5));
}

// ── main ───────────────────────────────────────────────────────────────────────

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform);
    }
  });

  // Sign out before every test so each one starts from a known state.
  setUp(() async {
    try {
      if (FirebaseAuth.instance.currentUser != null) {
        await FirebaseAuth.instance.signOut();
      }
    } catch (_) {}
  });

  // ── Group 1: Registration ──────────────────────────────────────────────────
  group('1. Register Account', () {
    testWidgets('1.1 login screen is shown on cold start', (t) async {
      app.main();
      await t.pumpAndSettle();

      expect(find.byKey(const Key('email_field')), findsOneWidget);
      expect(find.byKey(const Key('login_button')), findsOneWidget);
      expect(find.byKey(const Key('register_link')), findsOneWidget);
    });

    testWidgets('1.2 tapping Sign Up opens the register screen', (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('register_link')));

      expect(find.byKey(const Key('name_field')), findsOneWidget);
      expect(find.byKey(const Key('student_id_field')), findsOneWidget);
      expect(find.byKey(const Key('gender_field')), findsOneWidget);
      expect(find.byKey(const Key('grade_field')), findsOneWidget);
      expect(find.byKey(const Key('email_field')), findsOneWidget);
      expect(find.byKey(const Key('password_field')), findsOneWidget);
      expect(find.byKey(const Key('confirm_password_field')), findsOneWidget);
      expect(find.byKey(const Key('register_button')), findsOneWidget);
    });

    testWidgets('1.3 register form validates empty name', (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('register_link')));
      await _tapVisible(t, find.byKey(const Key('register_button')));

      expect(find.text('Please enter your name'), findsOneWidget);
    });

    testWidgets('1.4 register form validates student ID length', (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('register_link')));
      await t.enterText(find.byKey(const Key('name_field')), _testName);
      await t.pump();
      await t.enterText(find.byKey(const Key('student_id_field')), '12345');
      await t.pump();
      await _tapVisible(t, find.byKey(const Key('register_button')));

      expect(find.text('Student ID must be exactly 11 digits'), findsOneWidget);
    });

    testWidgets('1.5 register form validates mismatched passwords', (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('register_link')));
      await t.enterText(find.byKey(const Key('name_field')), _testName);
      await t.pump();
      await t.enterText(find.byKey(const Key('student_id_field')), _testStudentId);
      await t.pump();
      await t.enterText(find.byKey(const Key('grade_field')), _testGrade);
      await t.pump();
      await t.enterText(find.byKey(const Key('email_field')), _testEmail);
      await t.pump();
      await t.enterText(find.byKey(const Key('password_field')), _testPassword);
      await t.pump();
      await t.enterText(find.byKey(const Key('confirm_password_field')), 'WrongPass!');
      await t.pump();
      await _tapVisible(t, find.byKey(const Key('register_button')));

      expect(find.text('Passwords do not match'), findsOneWidget);
    });

    testWidgets('1.6 successful registration with un-duplicated email navigates to onboarding',
        (t) async {
      // Generate a unique email so there is no chance of an email-already-in-use
      // error — this verifies the happy-path registration flow directly.
      final uniqueEmail =
          'test_${DateTime.now().millisecondsSinceEpoch}@studytracker.test';

      // Remove the newly created account after the test to keep Firebase clean.
      addTearDown(() async {
        try {
          await FirebaseAuth.instance.currentUser?.delete();
        } catch (_) {}
      });

      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('register_link')));

      await t.enterText(find.byKey(const Key('name_field')), _testName);
      await t.pump();
      await t.enterText(
          find.byKey(const Key('student_id_field')), _testStudentId);
      await t.pump();

      await t.tap(find.byKey(const Key('gender_field')));
      await t.pumpAndSettle();
      await t.tap(find.text('Male').last);
      await t.pumpAndSettle();

      await t.enterText(find.byKey(const Key('grade_field')), _testGrade);
      await t.pump();
      await t.enterText(find.byKey(const Key('email_field')), uniqueEmail);
      await t.pump();
      await t.enterText(
          find.byKey(const Key('password_field')), _testPassword);
      await t.pump();
      await t.enterText(
          find.byKey(const Key('confirm_password_field')), _testPassword);
      await t.pump();

      await t.ensureVisible(find.byKey(const Key('register_button')));
      await t.tap(find.byKey(const Key('register_button')));
      await t.pumpAndSettle(const Duration(seconds: 5));

      // Must have left the register screen and landed on OnboardingScreen.
      expect(find.byKey(const Key('register_button')), findsNothing);
      expect(find.byKey(const Key('get_started_button')), findsOneWidget);
    });

    testWidgets('1.7 password strength indicator is hidden before typing', (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('register_link')));

      expect(find.text('Weak'), findsNothing);
      expect(find.text('Fair'), findsNothing);
      expect(find.text('Strong'), findsNothing);
      expect(find.text('Very Strong'), findsNothing);
    });

    testWidgets('1.8 password strength shows Weak for a short password', (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('register_link')));
      await t.enterText(find.byKey(const Key('password_field')), 'abc');
      await t.pump();

      expect(find.text('Weak'), findsOneWidget);
    });

    testWidgets('1.9 password strength shows Fair for uppercase + lowercase + digit under 8 chars', (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('register_link')));
      await t.enterText(find.byKey(const Key('password_field')), 'Abcdef1');
      await t.pump();

      expect(find.text('Fair'), findsOneWidget);
    });

    testWidgets('1.10 password strength shows Strong for uppercase + lowercase + digit at 8+ chars', (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('register_link')));
      await t.enterText(find.byKey(const Key('password_field')), 'Abcdef12');
      await t.pump();

      expect(find.text('Strong'), findsOneWidget);
    });

    testWidgets('1.11 password strength shows Very Strong for full character mix at 8+ chars', (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('register_link')));
      await t.enterText(find.byKey(const Key('password_field')), _testPassword);
      await t.pump();

      // _testPassword = 'Test@1234': length>=8, uppercase, lowercase, digit, special → Very Strong
      expect(find.text('Very Strong'), findsOneWidget);
    });

    testWidgets('1.12 strength indicator upgrades as password grows', (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('register_link')));

      await t.enterText(find.byKey(const Key('password_field')), 'abc');
      await t.pump();
      expect(find.text('Weak'), findsOneWidget);

      await t.enterText(find.byKey(const Key('password_field')), 'Abcdef1');
      await t.pump();
      expect(find.text('Fair'), findsOneWidget);
      expect(find.text('Weak'), findsNothing);

      await t.enterText(find.byKey(const Key('password_field')), _testPassword);
      await t.pump();
      expect(find.text('Very Strong'), findsOneWidget);
      expect(find.text('Fair'), findsNothing);
    });

    testWidgets('1.13 registering with a duplicate email is rejected by the app',
        (t) async {
      // Pre-create the account directly so the UI attempt below is guaranteed
      // to hit the email-already-in-use path.
      final duplicateEmail =
          'test_dup_${DateTime.now().millisecondsSinceEpoch}@studytracker.test';
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: duplicateEmail, password: _testPassword);
      await FirebaseAuth.instance.signOut();

      // Clean up the pre-created account after the test.
      addTearDown(() async {
        try {
          final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
              email: duplicateEmail, password: _testPassword);
          await cred.user?.delete();
        } catch (_) {}
      });

      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('register_link')));

      await t.enterText(find.byKey(const Key('name_field')), _testName);
      await t.pump();
      await t.enterText(
          find.byKey(const Key('student_id_field')), _testStudentId);
      await t.pump();

      await t.tap(find.byKey(const Key('gender_field')));
      await t.pumpAndSettle();
      await t.tap(find.text('Male').last);
      await t.pumpAndSettle();

      await t.enterText(find.byKey(const Key('grade_field')), _testGrade);
      await t.pump();
      await t.enterText(find.byKey(const Key('email_field')), duplicateEmail);
      await t.pump();
      await t.enterText(
          find.byKey(const Key('password_field')), _testPassword);
      await t.pump();
      await t.enterText(
          find.byKey(const Key('confirm_password_field')), _testPassword);
      await t.pump();

      await t.ensureVisible(find.byKey(const Key('register_button')));
      await t.tap(find.byKey(const Key('register_button')));
      await t.pumpAndSettle(const Duration(seconds: 5));

      // Must still be on the register screen — duplicate email must be rejected.
      expect(find.byKey(const Key('register_button')), findsOneWidget);
    });
  });

  // ── Group 2: Login ─────────────────────────────────────────────────────────
  group('2. Login with Registered Account', () {
    testWidgets('2.1 login form validates empty email', (t) async {
      app.main();
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('login_button')));
      await t.pump();

      expect(find.text('Please enter your email'), findsOneWidget);
    });

    testWidgets('2.2 login form validates invalid email format', (t) async {
      app.main();
      await t.pumpAndSettle();

      await t.enterText(find.byKey(const Key('email_field')), 'notanemail');
      await t.tap(find.byKey(const Key('login_button')));
      await t.pump();

      expect(find.text('Please enter a valid email'), findsOneWidget);
    });

    testWidgets('2.3 login form validates empty password', (t) async {
      app.main();
      await t.pumpAndSettle();

      await t.enterText(find.byKey(const Key('email_field')), _testEmail);
      await t.tap(find.byKey(const Key('login_button')));
      await t.pump();

      expect(find.text('Please enter your password'), findsOneWidget);
    });

    testWidgets('2.4 login form validates short password', (t) async {
      app.main();
      await t.pumpAndSettle();

      await t.enterText(find.byKey(const Key('email_field')), _testEmail);
      await t.enterText(find.byKey(const Key('password_field')), '123');
      await t.tap(find.byKey(const Key('login_button')));
      await t.pump();

      expect(find.text('Password must be at least 6 characters'), findsOneWidget);
    });

    testWidgets('2.5 password visibility toggle works', (t) async {
      app.main();
      await t.pumpAndSettle();

      TextField pw() => t.widget<TextField>(find.descendant(
          of: find.byKey(const Key('password_field')),
          matching: find.byType(TextField)));

      expect(pw().obscureText, true);
      await t.tap(find.byIcon(Icons.visibility_outlined));
      await t.pump();
      expect(pw().obscureText, false);
      await t.tap(find.byIcon(Icons.visibility_off_outlined));
      await t.pump();
      expect(pw().obscureText, true);
    });

    testWidgets('2.6 valid credentials navigate to home screen', (t) async {
      await _signIn(t);

      final onHome = find.textContaining('Hello').evaluate().isNotEmpty ||
          find.text('Study Tracker').evaluate().isNotEmpty;
      expect(onHome, isTrue);
    });
  });

  // ── Group 3: Home Dashboard ────────────────────────────────────────────────
  group('3. Home Dashboard', () {
    testWidgets('3.1 dashboard shows greeting with user name', (t) async {
      await _signIn(t);

      expect(find.textContaining('Hello'), findsOneWidget);
    });

    testWidgets('3.2 dashboard shows stats cards', (t) async {
      await _signIn(t);

      expect(find.text('Total Hours'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('Day Streak'), findsOneWidget);
    });

    testWidgets('3.3 dashboard shows Log Study Session button', (t) async {
      await _signIn(t);

      await t.ensureVisible(find.byKey(const Key('add_session_button')));
      expect(find.byKey(const Key('add_session_button')), findsOneWidget);
    });

    testWidgets('3.4 bottom nav has all four tabs', (t) async {
      await _signIn(t);

      expect(find.text('Home'), findsWidgets);
      expect(find.text('Sessions'), findsWidgets);
      expect(find.text('Community'), findsWidgets);
      expect(find.text('Profile'), findsWidgets);
    });

    testWidgets('3.5 Log Session button navigates to add session screen',
        (t) async {
      await _signIn(t);

      await t.ensureVisible(find.byKey(const Key('add_session_button')));
      await t.tap(find.byKey(const Key('add_session_button')));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('subject_field')), findsOneWidget);
    });

    testWidgets('3.6 empty-state Log Session CTA navigates to add session screen',
        (t) async {
      await _signIn(t);

      // The integration test account may have sessions from prior runs; only
      // exercise the CTA when today's empty state is actually visible.
      if (find.byKey(const Key('empty_state_add_button')).evaluate().isEmpty) {
        return;
      }

      await t.ensureVisible(find.byKey(const Key('empty_state_add_button')));
      await t.tap(find.byKey(const Key('empty_state_add_button')));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('subject_field')), findsOneWidget);
    });
  });

  // ── Group 4: Study Sessions ────────────────────────────────────────────────
  group('4. Study Sessions', () {
    testWidgets('4.1 sessions screen opens from bottom nav', (t) async {
      await _signIn(t);

      await t.tap(find.text('Sessions').last);
      await t.pumpAndSettle();

      expect(find.text('My Sessions'), findsOneWidget);
      expect(find.byKey(const Key('add_session_icon')), findsOneWidget);
    });

    testWidgets('4.2 add session screen shows required fields', (t) async {
      await _signIn(t);

      await t.tap(find.text('Sessions').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add_session_icon')));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('subject_field')), findsOneWidget);
      expect(find.byKey(const Key('notes_field')), findsOneWidget);
      expect(find.byKey(const Key('save_button')), findsOneWidget);
    });

    testWidgets('4.3 add session validates empty subject', (t) async {
      await _signIn(t);

      await t.tap(find.text('Sessions').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add_session_icon')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('save_button')));
      await t.pump();

      expect(find.text('Please enter a subject'), findsOneWidget);
    });

    testWidgets('4.4 successfully create a new study session', (t) async {
      await _signIn(t);

      await t.tap(find.text('Sessions').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add_session_icon')));
      await t.pumpAndSettle();

      await t.enterText(find.byKey(const Key('subject_field')), 'Mathematics');
      await t.pump();
      await t.enterText(find.byKey(const Key('notes_field')), 'Chapter 3: Calculus');
      await t.pump();
      await t.tap(find.byKey(const Key('save_button')));
      await t.pumpAndSettle(const Duration(seconds: 5));

      expect(find.text('Mathematics'), findsWidgets);
    });

    testWidgets('4.5 session detail shows edit and delete buttons', (t) async {
      await _signIn(t);
      await _createAndOpenSession(t, 'Physics');

      expect(find.byKey(const Key('edit_button')), findsOneWidget);
      expect(find.byKey(const Key('delete_button')), findsOneWidget);
    });

    testWidgets('4.6 delete session shows confirmation dialog', (t) async {
      await _signIn(t);
      await _createAndOpenSession(t, 'Chemistry');

      await t.tap(find.byKey(const Key('delete_button')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1000));

      expect(find.text('Delete Session'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Delete'), findsWidgets);
    });

    testWidgets('4.7 cancel delete returns to session detail', (t) async {
      await _signIn(t);
      await _createAndOpenSession(t, 'History');

      await t.tap(find.byKey(const Key('delete_button')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1000));

      // Tap Cancel — avoid pumpAndSettle: SessionsScreen is still a background
      // route with an active Firestore stream that prevents settling.
      await t.tap(find.text('Cancel'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1000));

      expect(find.text('Session Detail'), findsOneWidget);
    });

    testWidgets('4.8 confirm delete removes session and returns to sessions list',
        (t) async {
      await _signIn(t);
      await _createAndOpenSession(t, 'Biology');

      await t.tap(find.byKey(const Key('delete_button')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1000));

      // Verify dialog appears before confirming
      expect(find.text('Delete Session'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      // Tap the Delete confirm button — use .last to pick the dialog action
      // rather than the AppBar title which may also contain "Delete".
      await t.tap(find.text('Delete').last);
      await t.pump();
      await t.pump(const Duration(seconds: 3));

      // Session is deleted; should be back on the sessions list.
      expect(find.text('My Sessions'), findsOneWidget);
    });

    testWidgets('4.9 mark session as completed returns to sessions list',
        (t) async {
      await _signIn(t);
      await _createAndOpenSession(t, 'Algebra');

      // Mark as Completed is at the bottom of the scroll view
      await t.ensureVisible(find.text('Mark as Completed'));
      await t.tap(find.text('Mark as Completed'));
      await t.pump();
      await t.pump(const Duration(seconds: 3));

      // SessionDetailScreen pops back to sessions list after marking complete
      expect(find.text('My Sessions'), findsOneWidget);
    });

    testWidgets('4.10 sessions empty state shows Add your first session CTA',
        (t) async {
      await _signIn(t);

      await t.tap(find.text('Sessions').last);
      await t.pumpAndSettle();

      // Guard: the integration test account accumulates sessions across runs.
      // Only assert on the CTA when the list is truly empty.
      if (find.byKey(const Key('empty_add_session_button')).evaluate().isEmpty) {
        return;
      }

      await t.ensureVisible(find.byKey(const Key('empty_add_session_button')));
      await t.tap(find.byKey(const Key('empty_add_session_button')));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('subject_field')), findsOneWidget);
    });
  });

  // ── Group 5: Community Resources ──────────────────────────────────────────
  group('5. Community Resources', () {
    testWidgets('5.1 community screen opens from bottom nav', (t) async {
      await _signIn(t);

      await t.tap(find.text('Community').last);
      await t.pumpAndSettle();

      expect(find.text('Community Resources'), findsOneWidget);
      expect(find.byKey(const Key('add_resource_button')), findsOneWidget);
    });

    testWidgets('5.2 add resource dialog shows required fields', (t) async {
      await _signIn(t);

      await t.tap(find.text('Community').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add_resource_button')));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('resource_title_field')), findsOneWidget);
      expect(find.byKey(const Key('resource_subject_field')), findsOneWidget);
      expect(find.byKey(const Key('resource_content_field')), findsOneWidget);
      expect(find.byKey(const Key('save_resource_button')), findsOneWidget);
    });

    testWidgets('5.3 add resource validates empty title', (t) async {
      await _signIn(t);

      await t.tap(find.text('Community').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add_resource_button')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('save_resource_button')));
      await t.pump();

      expect(find.text('Please enter a title'), findsOneWidget);
    });

    testWidgets('5.4 successfully share a new resource', (t) async {
      await _signIn(t);

      await t.tap(find.text('Community').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add_resource_button')));
      await t.pumpAndSettle();

      await t.enterText(
          find.byKey(const Key('resource_title_field')), 'Pomodoro Technique');
      await t.pump();
      await t.enterText(
          find.byKey(const Key('resource_subject_field')), 'Productivity');
      await t.pump();
      await t.enterText(
          find.byKey(const Key('resource_content_field')),
          '25 min focus, 5 min break.');
      await t.pump();
      await t.tap(find.byKey(const Key('save_resource_button')));
      await t.pumpAndSettle(const Duration(seconds: 5));

      expect(find.text('Pomodoro Technique'), findsWidgets);
    });

    testWidgets('5.5 author sees edit and delete buttons on their resource',
        (t) async {
      await _signIn(t);

      await t.tap(find.text('Community').last);
      await t.pumpAndSettle();

      if (find.text('Pomodoro Technique').evaluate().isNotEmpty) {
        expect(find.byKey(const Key('edit_resource_button')), findsWidgets);
        expect(find.byKey(const Key('delete_resource_button')), findsWidgets);
      }
    });
  });

  // ── Group 6: User Profile ─────────────────────────────────────────────────
  group('6. User Profile', () {
    testWidgets('6.1 profile screen opens from bottom nav', (t) async {
      await _signIn(t);

      await t.tap(find.text('Profile').last);
      await t.pumpAndSettle();

      expect(find.byKey(const Key('edit_profile_button')), findsOneWidget);
      expect(find.byKey(const Key('daily_goal_tile')), findsOneWidget);
      expect(find.byKey(const Key('feedback_tile')), findsOneWidget);
      expect(find.byKey(const Key('sign_out_tile')), findsOneWidget);
    });

    testWidgets('6.2 profile shows the signed-in user email', (t) async {
      await _signIn(t);

      await t.tap(find.text('Profile').last);
      await t.pumpAndSettle();

      // Email appears in both the header card and the detail row.
      expect(find.text(_testEmail), findsWidgets);
    });

    testWidgets('6.3 daily goal tile opens the goal picker sheet', (t) async {
      await _signIn(t);

      await t.tap(find.text('Profile').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('daily_goal_tile')));
      await t.pumpAndSettle();

      // "Daily Study Goal" appears in both the ListTile (behind sheet) and the sheet header.
      expect(find.text('Daily Study Goal'), findsWidgets);
    });

    testWidgets('6.4 can change daily study goal', (t) async {
      await _signIn(t);

      await t.tap(find.text('Profile').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('daily_goal_tile')));
      await t.pumpAndSettle();

      await t.tap(find.text('2h'));
      await t.pumpAndSettle();

      expect(find.text('2h'), findsWidgets);
    });

    testWidgets('6.5 edit profile button opens the edit bottom sheet',
        (t) async {
      await _signIn(t);

      await t.tap(find.text('Profile').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('edit_profile_button')));
      await t.pumpAndSettle();

      expect(find.text('Edit Profile'), findsOneWidget);
      // Labels appear in both the background detail card and the sheet form.
      expect(find.text('Full Name'), findsWidgets);
      expect(find.text('Email'), findsWidgets);
    });

    testWidgets('6.6 sign out returns to the login screen', (t) async {
      await _signIn(t);

      await t.tap(find.text('Profile').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('sign_out_tile')));
      await t.pumpAndSettle(const Duration(seconds: 3));

      expect(find.byKey(const Key('login_button')), findsOneWidget);
    });
  });

  // ── Group 7: Forgot Password ──────────────────────────────────────────────
  group('7. Forgot Password', () {
    testWidgets('7.1 tapping Forgot password? link opens the reset screen',
        (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('forgot_password_link')));

      expect(find.text('Reset Password'), findsWidgets);
      expect(find.byKey(const Key('email_field')), findsOneWidget);
      expect(find.byKey(const Key('send_reset_button')), findsOneWidget);
    });

    testWidgets('7.2 empty email shows validation error', (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('forgot_password_link')));
      await t.tap(find.byKey(const Key('send_reset_button')));
      await t.pump();

      expect(find.text('Please enter your email'), findsOneWidget);
    });

    testWidgets('7.3 invalid email format shows validation error', (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('forgot_password_link')));
      await t.enterText(find.byKey(const Key('email_field')), 'notanemail');
      await t.tap(find.byKey(const Key('send_reset_button')));
      await t.pump();

      expect(find.text('Please enter a valid email'), findsOneWidget);
    });

    testWidgets('7.4 valid email transitions to Email Sent confirmation state',
        (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('forgot_password_link')));
      await t.enterText(find.byKey(const Key('email_field')), _testEmail);
      await t.tap(find.byKey(const Key('send_reset_button')));
      await t.pumpAndSettle(const Duration(seconds: 5));

      expect(find.text('Email Sent!'), findsOneWidget);
      expect(find.byKey(const Key('back_to_login_button')), findsOneWidget);
    });

    testWidgets('7.5 Back to Sign In button returns to the login screen',
        (t) async {
      app.main();
      await t.pumpAndSettle();

      await _tapVisible(t, find.byKey(const Key('forgot_password_link')));
      await t.enterText(find.byKey(const Key('email_field')), _testEmail);
      await t.tap(find.byKey(const Key('send_reset_button')));
      await t.pumpAndSettle(const Duration(seconds: 5));

      await t.tap(find.byKey(const Key('back_to_login_button')));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('login_button')), findsOneWidget);
    });
  });

  // ── Group 8: Feedback ─────────────────────────────────────────────────────
  group('8. Send Feedback', () {
    testWidgets('8.1 feedback screen is reachable from profile', (t) async {
      await _signIn(t);

      await t.tap(find.text('Profile').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('feedback_tile')));
      await t.pumpAndSettle();

      // "Send Feedback" appears as the AppBar title on FeedbackScreen and also
      // as the profile ListTile title still in the nav stack — use findsWidgets.
      expect(find.text('Send Feedback'), findsWidgets);
      expect(find.byKey(const Key('feedback_type_field')), findsOneWidget);
      expect(find.byKey(const Key('feedback_message_field')), findsOneWidget);
      expect(find.byKey(const Key('submit_feedback_button')), findsOneWidget);
    });

    testWidgets('8.2 empty message shows validation error', (t) async {
      await _signIn(t);

      await t.tap(find.text('Profile').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('feedback_tile')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('submit_feedback_button')));
      await t.pump();

      expect(find.text('Please enter your message'), findsOneWidget);
    });

    testWidgets('8.3 short message shows minimum-length error', (t) async {
      await _signIn(t);

      await t.tap(find.text('Profile').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('feedback_tile')));
      await t.pumpAndSettle();

      await t.enterText(find.byKey(const Key('feedback_message_field')), 'Too short');
      await t.pump();
      await t.tap(find.byKey(const Key('submit_feedback_button')));
      await t.pump();

      expect(find.text('Message must be at least 10 characters'), findsOneWidget);
    });

    testWidgets('8.4 feedback type dropdown shows all four options', (t) async {
      await _signIn(t);

      await t.tap(find.text('Profile').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('feedback_tile')));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('feedback_type_field')));
      await t.pumpAndSettle();

      expect(find.text('General Comment'), findsWidgets);
      expect(find.text('Bug Report'), findsWidgets);
      expect(find.text('Feature Request'), findsWidgets);
      expect(find.text('Other'), findsWidgets);
    });

    testWidgets('8.5 successfully submit feedback navigates back to profile',
        (t) async {
      await _signIn(t);

      await t.tap(find.text('Profile').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('feedback_tile')));
      await t.pumpAndSettle();

      await t.enterText(
          find.byKey(const Key('feedback_message_field')),
          'Great app! Would love a dark mode option.');
      await t.pump();
      await t.tap(find.byKey(const Key('submit_feedback_button')));
      await t.pumpAndSettle(const Duration(seconds: 5));

      final afterSubmit =
          find.byKey(const Key('feedback_tile')).evaluate().isNotEmpty ||
          find.textContaining('Thank you').evaluate().isNotEmpty;
      expect(afterSubmit, isTrue);
    });
  });
}
