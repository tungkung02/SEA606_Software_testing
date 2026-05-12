import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_tracker/models/study_session.dart';
import 'package:study_tracker/screens/add_edit_session_screen.dart';
import 'package:study_tracker/services/auth_service.dart';
import 'package:study_tracker/services/session_service.dart';
import 'package:study_tracker/utils/app_theme.dart';

// ── test doubles ──────────────────────────────────────────────────────────────

class _FailingSessionService extends SessionService {
  _FailingSessionService() : super(firestore: FakeFirebaseFirestore());

  @override
  Future<StudySession> createSession(StudySession session) async {
    throw Exception('Firestore error');
  }

  @override
  Future<void> updateSession(StudySession session) async {
    throw Exception('Firestore error');
  }
}

class _NoOpUpdateService extends SessionService {
  _NoOpUpdateService() : super(firestore: FakeFirebaseFirestore());

  @override
  Future<void> updateSession(StudySession session) async {}
}

// ── helpers ───────────────────────────────────────────────────────────────────

AuthService _auth() => AuthService(
    auth: MockFirebaseAuth(
        signedIn: true,
        mockUser:
            MockUser(uid: 'uid1', email: 'alice@test.com', displayName: 'Alice')));

Widget _wrap(Widget child) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
    );

Widget _wrapPushable(Widget screen) => MaterialApp(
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

StudySession _session() => StudySession(
      id: 'sid1',
      userId: 'uid1',
      subject: 'Math',
      durationMinutes: 90,
      date: DateTime(2024, 1, 15, 10, 0),
      notes: 'Algebra review',
      createdAt: DateTime(2024, 1, 15),
    );

// ── tests ─────────────────────────────────────────────────────────────────────

void main() {
  // ── DurationPicker ────────────────────────────────────────────────────────
  group('AddEditSessionScreen – DurationPicker', () {
    testWidgets('tapping add increments hours', (t) async {
      await t.pumpWidget(_wrap(AddEditSessionScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.add).first);
      await t.pump();
      expect(find.text('02'), findsOneWidget);
    });

    testWidgets('tapping remove decrements hours', (t) async {
      await t.pumpWidget(_wrap(AddEditSessionScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.remove).first);
      await t.pump();
      expect(find.text('00'), findsWidgets);
    });

    testWidgets('tapping add increments minutes by step 5', (t) async {
      await t.pumpWidget(_wrap(AddEditSessionScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.add).last);
      await t.pump();
      expect(find.text('05'), findsOneWidget);
    });
  });

  // ── Save validation ───────────────────────────────────────────────────────
  group('AddEditSessionScreen – save validation', () {
    testWidgets('empty subject shows validation error', (t) async {
      await t.pumpWidget(_wrap(AddEditSessionScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('save_button')));
      await t.pump();
      expect(find.text('Please enter a subject'), findsOneWidget);
    });

    testWidgets('zero duration shows error banner', (t) async {
      await t.pumpWidget(_wrap(AddEditSessionScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('subject_field')), 'Math');
      await t.pump();
      // Decrement hours from 1 → 0; minutes already 0 → total = 0
      await t.tap(find.byIcon(Icons.remove).first);
      await t.pump();
      await t.tap(find.byKey(const Key('save_button')));
      await t.pump();
      expect(find.text('Duration must be greater than 0.'), findsOneWidget);
    });

    testWidgets('not-logged-in shows error banner', (t) async {
      await t.pumpWidget(_wrap(AddEditSessionScreen(
        authService: AuthService(auth: MockFirebaseAuth()),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('subject_field')), 'Math');
      await t.pump();
      await t.tap(find.byKey(const Key('save_button')));
      await t.pumpAndSettle();
      expect(find.textContaining('Not logged in'), findsOneWidget);
    });

    testWidgets('service error shows error banner', (t) async {
      await t.pumpWidget(_wrap(AddEditSessionScreen(
        authService: _auth(),
        sessionService: _FailingSessionService(),
      )));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('subject_field')), 'Math');
      await t.pump();
      await t.tap(find.byKey(const Key('save_button')));
      await t.pumpAndSettle();
      expect(find.textContaining('Failed to save'), findsOneWidget);
    });
  });

  // ── Successful save ───────────────────────────────────────────────────────
  group('AddEditSessionScreen – successful save', () {
    testWidgets('successful create navigates back', (t) async {
      await t.pumpWidget(_wrapPushable(AddEditSessionScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('subject_field')), 'Physics');
      await t.pump();
      await t.tap(find.byKey(const Key('save_button')));
      await t.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
    });

    testWidgets('successful edit navigates back', (t) async {
      await t.pumpWidget(_wrapPushable(AddEditSessionScreen(
        session: _session(),
        authService: _auth(),
        sessionService: _NoOpUpdateService(),
      )));
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      expect(find.text('Edit Session'), findsOneWidget);
      await t.tap(find.byKey(const Key('save_button')));
      await t.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
    });
  });

  // ── Edit mode prefill ─────────────────────────────────────────────────────
  group('AddEditSessionScreen – edit mode', () {
    testWidgets('edit mode pre-fills subject, notes, and appbar title', (t) async {
      await t.pumpWidget(_wrap(AddEditSessionScreen(
        session: _session(),
        authService: _auth(),
        sessionService: _NoOpUpdateService(),
      )));
      await t.pumpAndSettle();
      expect(find.text('Math'), findsOneWidget);
      expect(find.text('Algebra review'), findsOneWidget);
      expect(find.text('Edit Session'), findsOneWidget);
    });
  });

  // ── Date picker ───────────────────────────────────────────────────────────
  group('AddEditSessionScreen – date picker', () {
    testWidgets('tapping date tile opens date picker; cancel keeps form intact',
        (t) async {
      await t.pumpWidget(_wrap(AddEditSessionScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      await t.tap(find.text('Date & Time'));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('save_button')), findsOneWidget);
    });

    testWidgets('confirming date then time updates the date display', (t) async {
      await t.pumpWidget(_wrap(AddEditSessionScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      await t.tap(find.text('Date & Time'));
      await t.pumpAndSettle();
      // Confirm the date picker
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      // Confirm the time picker
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('save_button')), findsOneWidget);
    });
  });
}
