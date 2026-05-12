import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_tracker/screens/feedback_screen.dart';
import 'package:study_tracker/services/auth_service.dart';
import 'package:study_tracker/services/feedback_service.dart';
import 'package:study_tracker/utils/app_theme.dart';

// ── test doubles ──────────────────────────────────────────────────────────────

/// FeedbackService that always throws on submitFeedback.
class _FailingFeedbackService extends FeedbackService {
  _FailingFeedbackService() : super(firestore: FakeFirebaseFirestore());

  @override
  Future<void> submitFeedback({
    required String userId,
    required String userEmail,
    required String type,
    required String message,
  }) async {
    throw Exception('Network error');
  }
}

// ── helpers ───────────────────────────────────────────────────────────────────

AuthService _auth() => AuthService(
    auth: MockFirebaseAuth(
        signedIn: true,
        mockUser:
            MockUser(uid: 'uid1', email: 'alice@test.com', displayName: 'Alice')));

/// Wraps FeedbackScreen inside a parent Scaffold so Navigator.pop() works
/// and the ScaffoldMessenger can display the post-submit snackbar.
Widget _wrapPushable(FeedbackScreen screen) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Builder(
          builder: (ctx) => TextButton(
            onPressed: () =>
                Navigator.push(ctx, MaterialPageRoute(builder: (_) => screen)),
            child: const Text('Open'),
          ),
        ),
      ),
    );

Widget _wrap(Widget child) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
    );

// ── tests ─────────────────────────────────────────────────────────────────────

void main() {
  // ── Message validation ────────────────────────────────────────────────────
  group('FeedbackScreen – message validation', () {
    testWidgets('message shorter than 10 chars shows minimum-length error',
        (t) async {
      await t.pumpWidget(_wrap(FeedbackScreen(
        authService: _auth(),
        feedbackService: FeedbackService(firestore: FakeFirebaseFirestore()),
      )));
      await t.enterText(
          find.byKey(const Key('feedback_message_field')), 'Too short');
      await t.pump();
      await t.tap(find.byKey(const Key('submit_feedback_button')));
      await t.pump();
      expect(find.text('Message must be at least 10 characters'), findsOneWidget);
    });
  });

  // ── Type dropdown ─────────────────────────────────────────────────────────
  group('FeedbackScreen – type dropdown', () {
    testWidgets('selecting a different type updates the displayed value',
        (t) async {
      await t.pumpWidget(_wrap(FeedbackScreen(
        authService: _auth(),
        feedbackService: FeedbackService(firestore: FakeFirebaseFirestore()),
      )));
      await t.tap(find.byKey(const Key('feedback_type_field')));
      await t.pumpAndSettle();
      await t.tap(find.text('Bug Report').last);
      await t.pumpAndSettle();
      expect(find.text('Bug Report'), findsOneWidget);
    });

    testWidgets('all four options are present in the dropdown menu', (t) async {
      await t.pumpWidget(_wrap(FeedbackScreen(
        authService: _auth(),
        feedbackService: FeedbackService(firestore: FakeFirebaseFirestore()),
      )));
      await t.tap(find.byKey(const Key('feedback_type_field')));
      await t.pumpAndSettle();
      expect(find.text('General Comment'), findsWidgets);
      expect(find.text('Bug Report'), findsOneWidget);
      expect(find.text('Feature Request'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
    });
  });

  // ── Successful submit ─────────────────────────────────────────────────────
  group('FeedbackScreen – successful submit', () {
    testWidgets(
        'valid message submits, navigates back, and shows thank-you snackbar',
        (t) async {
      await t.pumpWidget(_wrapPushable(FeedbackScreen(
        authService: _auth(),
        feedbackService: FeedbackService(firestore: FakeFirebaseFirestore()),
      )));
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();

      await t.enterText(find.byKey(const Key('feedback_message_field')),
          'This app is really helpful, thank you!');
      await t.pump();
      await t.tap(find.byKey(const Key('submit_feedback_button')));
      await t.pumpAndSettle();

      // Navigated back to the home page.
      expect(find.text('Open'), findsOneWidget);
      // Snackbar is visible.
      expect(find.text('Thank you for your feedback!'), findsOneWidget);
    });
  });

  // ── Submit error ──────────────────────────────────────────────────────────
  group('FeedbackScreen – submit error', () {
    testWidgets('service failure shows error snackbar and stays on screen',
        (t) async {
      await t.pumpWidget(_wrap(FeedbackScreen(
        authService: _auth(),
        feedbackService: _FailingFeedbackService(),
      )));
      await t.enterText(find.byKey(const Key('feedback_message_field')),
          'This app is really helpful, thank you!');
      await t.pump();
      await t.tap(find.byKey(const Key('submit_feedback_button')));
      await t.pumpAndSettle();

      // Still on the feedback screen.
      expect(find.byKey(const Key('submit_feedback_button')), findsOneWidget);
      // Error snackbar shown.
      expect(find.textContaining('Exception'), findsOneWidget);
    });
  });
}
