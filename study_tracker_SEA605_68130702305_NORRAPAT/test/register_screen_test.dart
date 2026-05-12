import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_tracker/screens/register_screen.dart';
import 'package:study_tracker/services/auth_service.dart';
import 'package:study_tracker/services/user_profile_service.dart';
import 'package:study_tracker/utils/app_theme.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
      routes: {
        '/home': (_) => const Scaffold(body: Text('Home')),
        '/onboarding': (_) => const Scaffold(body: Text('OnboardingPage')),
      },
    );

AuthService _mockAuth() => AuthService(auth: MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid1', email: 'test@test.com'),
    ));

UserProfileService _profileService() =>
    UserProfileService(firestore: FakeFirebaseFirestore());

Future<void> _tapRegister(WidgetTester t) async {
  await t.ensureVisible(find.byKey(const Key('register_button')));
  await t.tap(find.byKey(const Key('register_button')));
  await t.pump();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // ── rendering ──────────────────────────────────────────────────────────────
  group('RegisterScreen – rendering', () {
    testWidgets('shows all form fields', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      expect(find.byKey(const Key('name_field')), findsOneWidget);
      expect(find.byKey(const Key('student_id_field')), findsOneWidget);
      expect(find.byKey(const Key('gender_field')), findsOneWidget);
      expect(find.byKey(const Key('grade_field')), findsOneWidget);
      expect(find.byKey(const Key('email_field')), findsOneWidget);
      expect(find.byKey(const Key('password_field')), findsOneWidget);
      expect(find.byKey(const Key('confirm_password_field')), findsOneWidget);
      expect(find.byKey(const Key('register_button')), findsOneWidget);
    });

    testWidgets('shows "Create Account" as page title', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      expect(find.text('Create Account'), findsWidgets);
    });

    testWidgets('shows welcome heading', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      expect(find.text('Welcome!'), findsOneWidget);
    });

    testWidgets('password fields are obscured by default', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      final pw = t.widget<TextField>(find.descendant(
          of: find.byKey(const Key('password_field')),
          matching: find.byType(TextField)));
      expect(pw.obscureText, true);
    });
  });

  // ── name validation ────────────────────────────────────────────────────────
  group('RegisterScreen – name validation', () {
    testWidgets('shows error when name is empty', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await _tapRegister(t);
      expect(find.text('Please enter your name'), findsOneWidget);
    });

    testWidgets('shows error when name is shorter than 2 characters', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('name_field')), 'A');
      await _tapRegister(t);
      expect(find.text('Name must be at least 2 characters'), findsOneWidget);
    });
  });

  // ── student ID validation ──────────────────────────────────────────────────
  group('RegisterScreen – student ID validation', () {
    testWidgets('shows error when student ID is empty', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('name_field')), 'Alice');
      await _tapRegister(t);
      expect(find.text('Please enter your student ID'), findsOneWidget);
    });

    testWidgets('shows error when student ID is fewer than 11 digits', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('name_field')), 'Alice');
      await t.enterText(find.byKey(const Key('student_id_field')), '12345');
      await _tapRegister(t);
      expect(find.text('Student ID must be exactly 11 digits'), findsOneWidget);
    });

    testWidgets('shows error when student ID is more than 11 digits', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('name_field')), 'Alice');
      await t.enterText(find.byKey(const Key('student_id_field')), '123456789012');
      await _tapRegister(t);
      expect(find.text('Student ID must be exactly 11 digits'), findsOneWidget);
    });

    testWidgets('shows error when student ID contains non-numeric characters', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('name_field')), 'Alice');
      await t.enterText(find.byKey(const Key('student_id_field')), 'ABCDEFGHIJK');
      await _tapRegister(t);
      expect(find.text('Student ID must be exactly 11 digits'), findsOneWidget);
    });
  });

  // ── email validation ───────────────────────────────────────────────────────
  group('RegisterScreen – email validation', () {
    testWidgets('shows error when email is empty', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('name_field')), 'Alice');
      await t.enterText(find.byKey(const Key('student_id_field')), '12345678901');
      await t.enterText(find.byKey(const Key('grade_field')), 'Year 1');
      await _tapRegister(t);
      expect(find.text('Please enter your email'), findsOneWidget);
    });

    testWidgets('shows error when email format is invalid', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('name_field')), 'Alice');
      await t.enterText(find.byKey(const Key('student_id_field')), '12345678901');
      await t.enterText(find.byKey(const Key('grade_field')), 'Year 1');
      await t.enterText(find.byKey(const Key('email_field')), 'bademail');
      await _tapRegister(t);
      expect(find.text('Please enter a valid email'), findsOneWidget);
    });
  });

  // ── password validation ────────────────────────────────────────────────────
  group('RegisterScreen – password validation', () {
    testWidgets('shows error when password is shorter than 6 characters', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('name_field')), 'Alice');
      await t.enterText(find.byKey(const Key('student_id_field')), '12345678901');
      await t.enterText(find.byKey(const Key('grade_field')), 'Year 1');
      await t.enterText(find.byKey(const Key('email_field')), 'alice@test.com');
      await t.enterText(find.byKey(const Key('password_field')), '123');
      await t.enterText(find.byKey(const Key('confirm_password_field')), '123');
      await _tapRegister(t);
      expect(find.text('Password must be at least 6 characters'), findsOneWidget);
    });

    testWidgets('shows error when passwords do not match', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('name_field')), 'Alice');
      await t.enterText(find.byKey(const Key('student_id_field')), '12345678901');
      await t.enterText(find.byKey(const Key('grade_field')), 'Year 1');
      await t.enterText(find.byKey(const Key('email_field')), 'alice@test.com');
      await t.enterText(find.byKey(const Key('password_field')), 'password123');
      await t.enterText(
          find.byKey(const Key('confirm_password_field')), 'different456');
      await _tapRegister(t);
      expect(find.text('Passwords do not match'), findsOneWidget);
    });

    testWidgets('shows error when confirm password is empty', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('name_field')), 'Alice');
      await t.enterText(find.byKey(const Key('student_id_field')), '12345678901');
      await t.enterText(find.byKey(const Key('grade_field')), 'Year 1');
      await t.enterText(find.byKey(const Key('email_field')), 'alice@test.com');
      await t.enterText(find.byKey(const Key('password_field')), 'password123');
      await _tapRegister(t);
      expect(find.text('Please confirm your password'), findsOneWidget);
    });
  });

  // ── registration flow ─────────────────────────────────────────────────────
  group('RegisterScreen – registration flow', () {
    Future<void> fillValidForm(WidgetTester t) async {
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

    testWidgets('successful registration navigates to onboarding', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.pumpAndSettle();
      await fillValidForm(t);
      await t.ensureVisible(find.byKey(const Key('register_button')));
      await t.tap(find.byKey(const Key('register_button')));
      await t.pumpAndSettle();
      expect(find.text('OnboardingPage'), findsOneWidget);
    });

    testWidgets('registration error shows error banner', (t) async {
      final mockAuth = MockFirebaseAuth();
      whenCalling(Invocation.method(#createUserWithEmailAndPassword, null,
              {#email: 'alice@test.com', #password: 'password123'}))
          .on(mockAuth)
          .thenThrow(FirebaseAuthException(code: 'email-already-in-use'));
      await t.pumpWidget(
          _wrap(RegisterScreen(
              authService: AuthService(auth: mockAuth),
              userProfileService: _profileService())));
      await t.pumpAndSettle();
      await fillValidForm(t);
      await t.ensureVisible(find.byKey(const Key('register_button')));
      await t.tap(find.byKey(const Key('register_button')));
      await t.pumpAndSettle();
      expect(find.textContaining('already exists'), findsOneWidget);
    });
  });

  // ── password strength indicator ───────────────────────────────────────────
  group('RegisterScreen – password strength indicator', () {
    testWidgets('indicator is hidden when password field is empty', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      expect(find.text('Weak'), findsNothing);
      expect(find.text('Fair'), findsNothing);
      expect(find.text('Strong'), findsNothing);
      expect(find.text('Very Strong'), findsNothing);
    });

    testWidgets('shows Weak for a password shorter than 6 characters', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('password_field')), 'abc');
      await t.pump();
      expect(find.text('Weak'), findsOneWidget);
    });

    testWidgets('shows Weak for a 6-character all-lowercase password', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('password_field')), 'abcdef');
      await t.pump();
      expect(find.text('Weak'), findsOneWidget);
    });

    testWidgets('shows Fair for uppercase + lowercase + digit under 8 chars', (t) async {
      // score: uppercase(+1) + lowercase(+1) + digit(+1) = 3 → Fair
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('password_field')), 'Abcdef1');
      await t.pump();
      expect(find.text('Fair'), findsOneWidget);
    });

    testWidgets('shows Strong for uppercase + lowercase + digit + length>=8', (t) async {
      // score: length>=8(+1) + uppercase(+1) + lowercase(+1) + digit(+1) = 4 → Strong
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('password_field')), 'Abcdef12');
      await t.pump();
      expect(find.text('Strong'), findsOneWidget);
    });

    testWidgets('shows Very Strong for uppercase + lowercase + digit + special + length>=8', (t) async {
      // score: length>=8(+1) + uppercase(+1) + lowercase(+1) + digit(+1) + special(+1) = 5 → Very Strong
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('password_field')), 'Abcdef12!');
      await t.pump();
      expect(find.text('Very Strong'), findsOneWidget);
    });

    testWidgets('indicator upgrades as password grows stronger', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('password_field')), 'abc');
      await t.pump();
      expect(find.text('Weak'), findsOneWidget);

      await t.enterText(find.byKey(const Key('password_field')), 'Abcdef1');
      await t.pump();
      expect(find.text('Fair'), findsOneWidget);
      expect(find.text('Weak'), findsNothing);

      await t.enterText(find.byKey(const Key('password_field')), 'Abcdef12!');
      await t.pump();
      expect(find.text('Very Strong'), findsOneWidget);
      expect(find.text('Fair'), findsNothing);
    });

    testWidgets('indicator disappears when password is cleared', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.enterText(find.byKey(const Key('password_field')), 'Abcdef12!');
      await t.pump();
      expect(find.text('Very Strong'), findsOneWidget);

      await t.enterText(find.byKey(const Key('password_field')), '');
      await t.pump();
      expect(find.text('Weak'), findsNothing);
      expect(find.text('Fair'), findsNothing);
      expect(find.text('Strong'), findsNothing);
      expect(find.text('Very Strong'), findsNothing);
    });
  });

  // ── pending display name ──────────────────────────────────────────────────
  group('RegisterScreen – pending display name', () {
    testWidgets('writes pending_display_name when displayName is null after registration',
        (t) async {
      SharedPreferences.setMockInitialValues({});

      final auth = AuthService(
          auth: MockFirebaseAuth(
              mockUser: MockUser(uid: 'uid1', email: 'test@test.com')));

      await t.pumpWidget(_wrap(RegisterScreen(
        authService: auth,
        userProfileService: UserProfileService(firestore: FakeFirebaseFirestore()),
      )));

      await t.enterText(find.byKey(const Key('name_field')), 'Alice Smith');
      await t.pump();
      await t.enterText(find.byKey(const Key('student_id_field')), '12345678901');
      await t.pump();
      await t.tap(find.byKey(const Key('gender_field')));
      await t.pumpAndSettle();
      await t.tap(find.text('Male').last);
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('grade_field')), 'Year 1');
      await t.pump();
      await t.enterText(find.byKey(const Key('email_field')), 'test@test.com');
      await t.pump();
      await t.enterText(find.byKey(const Key('password_field')), 'password123');
      await t.pump();
      await t.enterText(
          find.byKey(const Key('confirm_password_field')), 'password123');
      await t.pump();

      await t.ensureVisible(find.byKey(const Key('register_button')));
      await t.tap(find.byKey(const Key('register_button')));
      await t.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('pending_display_name'), 'Alice Smith');
    });
  });

  // ── interactions ──────────────────────────────────────────────────────────
  group('RegisterScreen – interactions', () {
    testWidgets('password visibility toggle shows and hides text', (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.tap(find.byIcon(Icons.visibility_outlined).first);
      await t.pump();
      final pw = t.widget<TextField>(find.descendant(
          of: find.byKey(const Key('password_field')),
          matching: find.byType(TextField)));
      expect(pw.obscureText, false);
    });

    testWidgets('confirm password visibility toggle works independently',
        (t) async {
      await t.pumpWidget(_wrap(RegisterScreen(authService: _mockAuth(), userProfileService: _profileService())));
      await t.tap(find.byIcon(Icons.visibility_outlined).last);
      await t.pump();
      final cf = t.widget<TextField>(find.descendant(
          of: find.byKey(const Key('confirm_password_field')),
          matching: find.byType(TextField)));
      expect(cf.obscureText, false);
    });

    testWidgets('Sign In link navigates back', (t) async {
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => Navigator.push(
                ctx,
                MaterialPageRoute(
                    builder: (_) =>
                        RegisterScreen(authService: _mockAuth(), userProfileService: _profileService()))),
            child: const Text('Go'),
          ),
        ),
      ));
      await t.tap(find.text('Go'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Sign In'));
      await t.tap(find.text('Sign In'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(find.text('Go'), findsOneWidget);
    });
  });
}
