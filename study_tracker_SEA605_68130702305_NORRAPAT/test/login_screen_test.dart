import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:study_tracker/screens/login_screen.dart';
import 'package:study_tracker/services/auth_service.dart';
import 'package:study_tracker/utils/app_routes.dart';
import 'package:study_tracker/utils/app_theme.dart';

Widget _wrap(Widget child, {Map<String, WidgetBuilder>? routes}) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
      routes: routes ?? {},
    );

AuthService _mockAuth() => AuthService(auth: MockFirebaseAuth());

void main() {
  // ── rendering ──────────────────────────────────────────────────────────────
  group('LoginScreen – rendering', () {
    testWidgets('shows email field', (t) async {
      await t.pumpWidget(_wrap(LoginScreen(authService: _mockAuth())));
      expect(find.byKey(const Key('email_field')), findsOneWidget);
    });

    testWidgets('shows password field', (t) async {
      await t.pumpWidget(_wrap(LoginScreen(authService: _mockAuth())));
      expect(find.byKey(const Key('password_field')), findsOneWidget);
    });

    testWidgets('shows Sign In button', (t) async {
      await t.pumpWidget(_wrap(LoginScreen(authService: _mockAuth())));
      expect(find.byKey(const Key('login_button')), findsOneWidget);
    });

    testWidgets('shows Sign Up link', (t) async {
      await t.pumpWidget(_wrap(LoginScreen(authService: _mockAuth())));
      expect(find.byKey(const Key('register_link')), findsOneWidget);
    });

    testWidgets('shows Forgot password? link', (t) async {
      await t.pumpWidget(_wrap(LoginScreen(authService: _mockAuth())));
      expect(find.byKey(const Key('forgot_password_link')), findsOneWidget);
    });

    testWidgets('shows app title "Study Tracker"', (t) async {
      await t.pumpWidget(_wrap(LoginScreen(authService: _mockAuth())));
      expect(find.text('Study Tracker'), findsOneWidget);
    });

    testWidgets('password field is obscured by default', (t) async {
      await t.pumpWidget(_wrap(LoginScreen(authService: _mockAuth())));
      final field = t.widget<TextField>(find.descendant(
          of: find.byKey(const Key('password_field')),
          matching: find.byType(TextField)));
      expect(field.obscureText, true);
    });
  });

  // ── form validation ────────────────────────────────────────────────────────
  group('LoginScreen – form validation', () {
    testWidgets('shows error when email is empty', (t) async {
      await t.pumpWidget(_wrap(LoginScreen(authService: _mockAuth())));
      await t.tap(find.byKey(const Key('login_button')));
      await t.pump();
      expect(find.text('Please enter your email'), findsOneWidget);
    });

    testWidgets('shows error when email format is invalid', (t) async {
      await t.pumpWidget(_wrap(LoginScreen(authService: _mockAuth())));
      await t.enterText(find.byKey(const Key('email_field')), 'notanemail');
      await t.tap(find.byKey(const Key('login_button')));
      await t.pump();
      expect(find.text('Please enter a valid email'), findsOneWidget);
    });

    testWidgets('shows error when password is empty', (t) async {
      await t.pumpWidget(_wrap(LoginScreen(authService: _mockAuth())));
      await t.enterText(find.byKey(const Key('email_field')), 'test@test.com');
      await t.tap(find.byKey(const Key('login_button')));
      await t.pump();
      expect(find.text('Please enter your password'), findsOneWidget);
    });

    testWidgets('shows error when password is shorter than 6 characters', (t) async {
      await t.pumpWidget(_wrap(LoginScreen(authService: _mockAuth())));
      await t.enterText(find.byKey(const Key('email_field')), 'test@test.com');
      await t.enterText(find.byKey(const Key('password_field')), '123');
      await t.tap(find.byKey(const Key('login_button')));
      await t.pump();
      expect(find.text('Password must be at least 6 characters'), findsOneWidget);
    });

    testWidgets('no errors shown on first render before any tap', (t) async {
      await t.pumpWidget(_wrap(LoginScreen(authService: _mockAuth())));
      expect(find.text('Please enter your email'), findsNothing);
      expect(find.text('Please enter your password'), findsNothing);
    });
  });

  // ── interactions ───────────────────────────────────────────────────────────
  group('LoginScreen – interactions', () {
    testWidgets('password toggle makes field visible', (t) async {
      await t.pumpWidget(_wrap(LoginScreen(authService: _mockAuth())));
      TextField pwField() => t.widget<TextField>(find.descendant(
          of: find.byKey(const Key('password_field')),
          matching: find.byType(TextField)));
      expect(pwField().obscureText, true);
      await t.tap(find.byIcon(Icons.visibility_outlined));
      await t.pump();
      expect(pwField().obscureText, false);
    });

    testWidgets('password toggle hides field again on second tap', (t) async {
      await t.pumpWidget(_wrap(LoginScreen(authService: _mockAuth())));
      await t.tap(find.byIcon(Icons.visibility_outlined));
      await t.pump();
      await t.tap(find.byIcon(Icons.visibility_off_outlined));
      await t.pump();
      final field = t.widget<TextField>(find.descendant(
          of: find.byKey(const Key('password_field')),
          matching: find.byType(TextField)));
      expect(field.obscureText, true);
    });

    testWidgets('Sign Up link navigates to register page', (t) async {
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: LoginScreen(authService: _mockAuth()),
        routes: {
          '/register': (_) => const Scaffold(body: Text('Register Page')),
        },
      ));
      await t.tap(find.byKey(const Key('register_link')));
      await t.pumpAndSettle();
      expect(find.text('Register Page'), findsOneWidget);
    });

    testWidgets('Forgot password link navigates to forgot-password route', (t) async {
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: LoginScreen(authService: _mockAuth()),
        routes: {
          AppRoutes.forgotPassword: (_) =>
              const Scaffold(body: Text('Forgot Password Page')),
        },
      ));
      await t.tap(find.byKey(const Key('forgot_password_link')));
      await t.pumpAndSettle();
      expect(find.text('Forgot Password Page'), findsOneWidget);
    });
  });

  // ── sign-in flow ──────────────────────────────────────────────────────────
  group('LoginScreen – sign-in flow', () {
    testWidgets('successful sign-in navigates to home route', (t) async {
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: LoginScreen(
            authService: AuthService(
                auth: MockFirebaseAuth(
                    mockUser: MockUser(uid: 'uid1', email: 'test@test.com')))),
        routes: {
          AppRoutes.home: (_) => const Scaffold(body: Text('HomePage')),
        },
      ));
      await t.enterText(find.byKey(const Key('email_field')), 'test@test.com');
      await t.enterText(find.byKey(const Key('password_field')), 'password123');
      await t.tap(find.byKey(const Key('login_button')));
      await t.pumpAndSettle();
      expect(find.text('HomePage'), findsOneWidget);
    });

    testWidgets('failed sign-in shows error banner with message', (t) async {
      final mockAuth = MockFirebaseAuth();
      whenCalling(Invocation.method(#signInWithEmailAndPassword, null,
              {#email: 'err@test.com', #password: 'password123'}))
          .on(mockAuth)
          .thenThrow(FirebaseAuthException(code: 'user-not-found'));
      await t.pumpWidget(_wrap(
          LoginScreen(authService: AuthService(auth: mockAuth))));
      await t.enterText(find.byKey(const Key('email_field')), 'err@test.com');
      await t.enterText(find.byKey(const Key('password_field')), 'password123');
      await t.tap(find.byKey(const Key('login_button')));
      await t.pumpAndSettle();
      expect(find.textContaining('No account found'), findsOneWidget);
    });

    testWidgets('error banner does not show raw "Exception:" prefix', (t) async {
      final mockAuth = MockFirebaseAuth();
      whenCalling(Invocation.method(#signInWithEmailAndPassword, null,
              {#email: 'err@test.com', #password: 'password123'}))
          .on(mockAuth)
          .thenThrow(FirebaseAuthException(code: 'invalid-credential'));
      await t.pumpWidget(_wrap(
          LoginScreen(authService: AuthService(auth: mockAuth))));
      await t.enterText(find.byKey(const Key('email_field')), 'err@test.com');
      await t.enterText(find.byKey(const Key('password_field')), 'password123');
      await t.tap(find.byKey(const Key('login_button')));
      await t.pumpAndSettle();
      expect(find.textContaining('Exception:'), findsNothing);
      expect(find.textContaining('Incorrect email or password'), findsOneWidget);
    });
  });
}
