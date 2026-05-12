import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_tracker/models/study_session.dart';
import 'package:study_tracker/screens/sessions_screen.dart';
import 'package:study_tracker/services/auth_service.dart';
import 'package:study_tracker/services/session_service.dart';
import 'package:study_tracker/utils/app_routes.dart';
import 'package:study_tracker/utils/app_theme.dart';

// ── test doubles ──────────────────────────────────────────────────────────────

class _ErrorSessionService extends SessionService {
  _ErrorSessionService() : super(firestore: FakeFirebaseFirestore());
  @override
  Stream<List<StudySession>> getSessionsStream(String uid) =>
      Stream.error(Exception('network error'));
}

// ── helpers ───────────────────────────────────────────────────────────────────

AuthService _auth() => AuthService(
    auth: MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'uid1', email: 'alice@test.com')));

StudySession _session({
  String id = 's1',
  String subject = 'Math',
  int mins = 60,
}) =>
    StudySession(
      id: id,
      userId: 'uid1',
      subject: subject,
      durationMinutes: mins,
      date: DateTime(2024, 3, 1, 10, 0),
      createdAt: DateTime(2024, 3, 1),
    );

Widget _wrap(Widget child, {Map<String, WidgetBuilder>? routes}) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
      routes: routes ?? {},
    );

// ── tests ─────────────────────────────────────────────────────────────────────

void main() {
  // ── error state ───────────────────────────────────────────────────────────
  group('SessionsScreen – error state', () {
    testWidgets('stream error shows error message', (t) async {
      await t.pumpWidget(_wrap(SessionsScreen(
        authService: _auth(),
        sessionService: _ErrorSessionService(),
      )));
      await t.pumpAndSettle();
      expect(find.text('Error loading sessions'), findsOneWidget);
    });
  });

  // ── add session button ────────────────────────────────────────────────────
  group('SessionsScreen – add session button', () {
    testWidgets('tapping add icon navigates to addSession route', (t) async {
      await t.pumpWidget(_wrap(
        SessionsScreen(
          authService: _auth(),
          sessionService: SessionService(firestore: FakeFirebaseFirestore()),
        ),
        routes: {
          AppRoutes.addSession: (_) =>
              const Scaffold(body: Text('AddSession')),
        },
      ));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add_session_icon')));
      await t.pumpAndSettle();
      expect(find.text('AddSession'), findsOneWidget);
    });
  });

  // ── filter chips ──────────────────────────────────────────────────────────
  group('SessionsScreen – filter chips', () {
    testWidgets('selecting a subject chip filters the session list', (t) async {
      final db = FakeFirebaseFirestore();
      final service = SessionService(firestore: db);
      await service.createSession(_session(id: 'a', subject: 'Math'));
      await service.createSession(_session(id: 'b', subject: 'Physics'));

      await t.pumpWidget(_wrap(SessionsScreen(
        authService: _auth(),
        sessionService: service,
      )));
      await t.pumpAndSettle();

      // Before filter: Math appears as chip + tile (2 widgets)
      expect(find.text('Math'), findsNWidgets(2));
      // Tap Physics chip to filter
      await t.tap(find.widgetWithText(FilterChip, 'Physics'));
      await t.pumpAndSettle();
      // After filter: Math tile gone, only the Math chip remains (1 widget)
      expect(find.text('Math'), findsOneWidget);
      // Physics tile still shows
      expect(find.text('Physics'), findsWidgets);
    });
  });

  // ── session tile navigation ───────────────────────────────────────────────
  group('SessionsScreen – session tile navigation', () {
    testWidgets('tapping session tile navigates to sessionDetail route',
        (t) async {
      final db = FakeFirebaseFirestore();
      final service = SessionService(firestore: db);
      await service.createSession(_session());

      await t.pumpWidget(_wrap(
        SessionsScreen(authService: _auth(), sessionService: service),
        routes: {
          AppRoutes.sessionDetail: (_) =>
              const Scaffold(body: Text('DetailPage')),
        },
      ));
      await t.pumpAndSettle();
      await t.tap(find.byType(Card).first);
      await t.pumpAndSettle();
      expect(find.text('DetailPage'), findsOneWidget);
    });
  });

  // ── empty state CTA ───────────────────────────────────────────────────────
  group('SessionsScreen – empty state CTA', () {
    testWidgets('shows Add your first session button when list is empty', (t) async {
      await t.pumpWidget(_wrap(SessionsScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('empty_add_session_button')), findsOneWidget);
    });

    testWidgets('tapping Add your first session navigates to addSession', (t) async {
      await t.pumpWidget(_wrap(
        SessionsScreen(
          authService: _auth(),
          sessionService: SessionService(firestore: FakeFirebaseFirestore()),
        ),
        routes: {
          AppRoutes.addSession: (_) => const Scaffold(body: Text('AddPage')),
        },
      ));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('empty_add_session_button')));
      await t.pumpAndSettle();
      expect(find.text('AddPage'), findsOneWidget);
    });
  });

  // ── delete dialog ─────────────────────────────────────────────────────────
  group('SessionsScreen – delete dialog', () {
    testWidgets('confirming delete shows "Session deleted" snackbar', (t) async {
      final db = FakeFirebaseFirestore();
      final service = SessionService(firestore: db);
      await service.createSession(_session());

      await t.pumpWidget(_wrap(SessionsScreen(
        authService: _auth(),
        sessionService: service,
      )));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.delete_outline));
      await t.pumpAndSettle();
      await t.tap(find.text('Delete'));
      await t.pumpAndSettle();
      expect(find.text('Session deleted'), findsOneWidget);
    });

    testWidgets('cancelling delete keeps the session visible', (t) async {
      final db = FakeFirebaseFirestore();
      final service = SessionService(firestore: db);
      await service.createSession(_session());

      await t.pumpWidget(_wrap(SessionsScreen(
        authService: _auth(),
        sessionService: service,
      )));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.delete_outline));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(find.text('Math'), findsWidgets);
    });
  });
}
