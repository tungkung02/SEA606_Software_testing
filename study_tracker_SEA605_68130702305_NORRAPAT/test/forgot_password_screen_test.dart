import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:study_tracker/screens/forgot_password_screen.dart';
import 'package:study_tracker/services/auth_service.dart';
import 'package:study_tracker/utils/app_theme.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
    );

AuthService _mockAuth() => AuthService(auth: MockFirebaseAuth());

AuthService _failingAuth() {
  final mock = MockFirebaseAuth();
  whenCalling(
    Invocation.method(
        #sendPasswordResetEmail, null, {#email: 'err@test.com'}),
  ).on(mock).thenThrow(
      FirebaseAuthException(code: 'network-request-failed'));
  return AuthService(auth: mock);
}

void main() {
  // ── rendering ──────────────────────────────────────────────────────────────
  group('ForgotPasswordScreen – rendering', () {
    testWidgets('shows email field', (t) async {
      await t.pumpWidget(_wrap(ForgotPasswordScreen(authService: _mockAuth())));
      expect(find.byKey(const Key('email_field')), findsOneWidget);
    });

    testWidgets('shows Send Reset Link button', (t) async {
      await t.pumpWidget(_wrap(ForgotPasswordScreen(authService: _mockAuth())));
      expect(find.byKey(const Key('send_reset_button')), findsOneWidget);
    });

    testWidgets('does not show sent state initially', (t) async {
      await t.pumpWidget(_wrap(ForgotPasswordScreen(authService: _mockAuth())));
      expect(find.text('Email Sent!'), findsNothing);
    });
  });

  // ── form validation ────────────────────────────────────────────────────────
  group('ForgotPasswordScreen – form validation', () {
    testWidgets('shows error when email is empty', (t) async {
      await t.pumpWidget(_wrap(ForgotPasswordScreen(authService: _mockAuth())));
      await t.tap(find.byKey(const Key('send_reset_button')));
      await t.pump();
      expect(find.text('Please enter your email'), findsOneWidget);
    });

    testWidgets('shows error when email format is invalid', (t) async {
      await t.pumpWidget(_wrap(ForgotPasswordScreen(authService: _mockAuth())));
      await t.enterText(find.byKey(const Key('email_field')), 'notanemail');
      await t.tap(find.byKey(const Key('send_reset_button')));
      await t.pump();
      expect(find.text('Please enter a valid email'), findsOneWidget);
    });

    testWidgets('no errors shown before first tap', (t) async {
      await t.pumpWidget(_wrap(ForgotPasswordScreen(authService: _mockAuth())));
      expect(find.text('Please enter your email'), findsNothing);
    });
  });

  // ── success flow ───────────────────────────────────────────────────────────
  group('ForgotPasswordScreen – success flow', () {
    testWidgets('transitions to sent state after successful submit', (t) async {
      await t.pumpWidget(_wrap(ForgotPasswordScreen(authService: _mockAuth())));
      await t.enterText(
          find.byKey(const Key('email_field')), 'test@test.com');
      await t.tap(find.byKey(const Key('send_reset_button')));
      await t.pumpAndSettle();
      expect(find.text('Email Sent!'), findsOneWidget);
    });

    testWidgets('sent state shows the submitted email address', (t) async {
      await t.pumpWidget(_wrap(ForgotPasswordScreen(authService: _mockAuth())));
      await t.enterText(
          find.byKey(const Key('email_field')), 'test@test.com');
      await t.tap(find.byKey(const Key('send_reset_button')));
      await t.pumpAndSettle();
      expect(find.textContaining('test@test.com'), findsOneWidget);
    });

    testWidgets('sent state shows Back to Sign In button', (t) async {
      await t.pumpWidget(_wrap(ForgotPasswordScreen(authService: _mockAuth())));
      await t.enterText(
          find.byKey(const Key('email_field')), 'test@test.com');
      await t.tap(find.byKey(const Key('send_reset_button')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('back_to_login_button')), findsOneWidget);
    });

    testWidgets('Back to Sign In button pops the screen', (t) async {
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: Text('Login')),
        routes: {
          '/forgot': (_) =>
              ForgotPasswordScreen(authService: _mockAuth()),
        },
      ));
      // Navigate to ForgotPasswordScreen
      final NavigatorState nav = t.state(find.byType(Navigator));
      nav.pushNamed('/forgot');
      await t.pumpAndSettle();
      // Complete the flow
      await t.enterText(
          find.byKey(const Key('email_field')), 'test@test.com');
      await t.tap(find.byKey(const Key('send_reset_button')));
      await t.pumpAndSettle();
      // Tap Back to Sign In
      await t.tap(find.byKey(const Key('back_to_login_button')));
      await t.pumpAndSettle();
      expect(find.text('Login'), findsOneWidget);
    });
  });

  // ── error flow ─────────────────────────────────────────────────────────────
  group('ForgotPasswordScreen – error flow', () {
    testWidgets('shows error box when submit fails', (t) async {
      await t
          .pumpWidget(_wrap(ForgotPasswordScreen(authService: _failingAuth())));
      await t.enterText(find.byKey(const Key('email_field')), 'err@test.com');
      await t.tap(find.byKey(const Key('send_reset_button')));
      await t.pumpAndSettle();
      expect(find.textContaining('Network error'), findsOneWidget);
    });

    testWidgets('stays in input state after failure', (t) async {
      await t
          .pumpWidget(_wrap(ForgotPasswordScreen(authService: _failingAuth())));
      await t.enterText(find.byKey(const Key('email_field')), 'err@test.com');
      await t.tap(find.byKey(const Key('send_reset_button')));
      await t.pumpAndSettle();
      expect(find.text('Email Sent!'), findsNothing);
      expect(find.byKey(const Key('send_reset_button')), findsOneWidget);
    });
  });
}
