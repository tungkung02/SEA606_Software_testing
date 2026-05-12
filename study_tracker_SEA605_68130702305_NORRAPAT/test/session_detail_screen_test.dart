import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_tracker/models/study_session.dart';
import 'package:study_tracker/screens/session_detail_screen.dart';
import 'package:study_tracker/services/session_service.dart';
import 'package:study_tracker/utils/app_routes.dart';
import 'package:study_tracker/utils/app_theme.dart';

// ── test doubles ──────────────────────────────────────────────────────────────

class _NoOpSessionService extends SessionService {
  _NoOpSessionService() : super(firestore: FakeFirebaseFirestore());
  @override
  Future<void> updateSession(StudySession session) async {}
  @override
  Future<void> deleteSession(String id) async {}
}

class _ThrowingSessionService extends SessionService {
  _ThrowingSessionService() : super(firestore: FakeFirebaseFirestore());
  @override
  Future<void> updateSession(StudySession session) async =>
      throw Exception('Firestore unavailable');
  @override
  Future<void> deleteSession(String id) async {}
}

class _SlowSessionService extends SessionService {
  _SlowSessionService() : super(firestore: FakeFirebaseFirestore());
  @override
  Future<void> updateSession(StudySession session) =>
      Future.delayed(const Duration(seconds: 5));
}

// ── helpers ───────────────────────────────────────────────────────────────────

StudySession _session({bool isCompleted = false}) => StudySession(
      id: 'sid1',
      userId: 'uid1',
      subject: 'Mathematics',
      durationMinutes: 90,
      date: DateTime(2024, 3, 15, 10, 0),
      notes: 'Chapter 5 review',
      isCompleted: isCompleted,
      createdAt: DateTime(2024, 3, 15),
    );

Widget _wrap(Widget child, {Map<String, WidgetBuilder>? routes}) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
      routes: routes ?? {},
    );

Widget _wrapPushable(Widget screen, {Map<String, WidgetBuilder>? routes}) =>
    MaterialApp(
      theme: AppTheme.lightTheme,
      routes: routes ?? {},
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

// ── tests ─────────────────────────────────────────────────────────────────────

void main() {
  // ── rendering ────────────────────────────────────────────────────────────
  group('SessionDetailScreen – rendering', () {
    testWidgets('shows session subject and duration', (t) async {
      await t.pumpWidget(_wrap(
          SessionDetailScreen(session: _session(), sessionService: _NoOpSessionService())));
      await t.pumpAndSettle();
      expect(find.text('Mathematics'), findsWidgets);
      expect(find.text('1h 30m'), findsWidgets);
    });

    testWidgets('shows notes when session has notes', (t) async {
      await t.pumpWidget(_wrap(
          SessionDetailScreen(session: _session(), sessionService: _NoOpSessionService())));
      await t.pumpAndSettle();
      expect(find.text('Chapter 5 review'), findsOneWidget);
    });
  });

  // ── edit button ───────────────────────────────────────────────────────────
  group('SessionDetailScreen – edit button', () {
    testWidgets('tapping edit navigates to addSession route', (t) async {
      await t.pumpWidget(_wrap(
        SessionDetailScreen(
            session: _session(), sessionService: _NoOpSessionService()),
        routes: {
          AppRoutes.addSession: (_) =>
              const Scaffold(body: Text('EditPage')),
        },
      ));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('edit_button')));
      await t.pumpAndSettle();
      expect(find.text('EditPage'), findsOneWidget);
    });
  });

  // ── delete dialog ─────────────────────────────────────────────────────────
  group('SessionDetailScreen – delete dialog', () {
    testWidgets('tapping delete button shows confirmation dialog', (t) async {
      await t.pumpWidget(_wrap(
          SessionDetailScreen(session: _session(), sessionService: _NoOpSessionService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('delete_button')));
      await t.pumpAndSettle();
      expect(find.text('Delete Session'), findsOneWidget);
    });

    testWidgets('confirming delete pops the screen', (t) async {
      await t.pumpWidget(_wrapPushable(
          SessionDetailScreen(session: _session(), sessionService: _NoOpSessionService())));
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('delete_button')));
      await t.pumpAndSettle();
      await t.tap(find.text('Delete'));
      await t.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
    });

    testWidgets('cancelling delete keeps the detail screen visible', (t) async {
      await t.pumpWidget(_wrap(
          SessionDetailScreen(session: _session(), sessionService: _NoOpSessionService())));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('delete_button')));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(find.text('Session Detail'), findsOneWidget);
    });
  });

  // ── mark as completed ─────────────────────────────────────────────────────
  group('SessionDetailScreen – mark as completed', () {
    testWidgets('tapping Mark as Completed shows snackbar and pops', (t) async {
      await t.pumpWidget(_wrapPushable(
          SessionDetailScreen(
              session: _session(isCompleted: false),
              sessionService: _NoOpSessionService())));
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      await t.tap(find.text('Mark as Completed'));
      await t.pumpAndSettle();
      expect(find.text('Session marked as completed!'), findsOneWidget);
    });
  });

  // ── mark-complete error path ──────────────────────────────────────────────
  group('SessionDetailScreen – mark-complete error handling', () {
    testWidgets('Firestore failure shows error snackbar and keeps screen open',
        (t) async {
      await t.pumpWidget(_wrapPushable(
        SessionDetailScreen(
          session: _session(isCompleted: false),
          sessionService: _ThrowingSessionService(),
        ),
      ));
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      await t.tap(find.text('Mark as Completed'));
      await t.pumpAndSettle();
      expect(find.textContaining('Failed to update'), findsOneWidget);
      expect(find.text('Session Detail'), findsOneWidget);
    });

    testWidgets('Firestore failure on unmark shows error snackbar and keeps screen open',
        (t) async {
      await t.pumpWidget(_wrapPushable(
        SessionDetailScreen(
          session: _session(isCompleted: true),
          sessionService: _ThrowingSessionService(),
        ),
      ));
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      await t.tap(find.text('Unmark as Completed'));
      await t.pumpAndSettle();
      expect(find.textContaining('Failed to update'), findsOneWidget);
      expect(find.text('Session Detail'), findsOneWidget);
    });
  });

  // ── loading state ─────────────────────────────────────────────────────────
  group('SessionDetailScreen – loading state', () {
    testWidgets(
        'Mark as Completed button is disabled while async update is in flight',
        (t) async {
      await t.pumpWidget(_wrapPushable(
        SessionDetailScreen(
          session: _session(isCompleted: false),
          sessionService: _SlowSessionService(),
        ),
      ));
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();

      // Tap the button and render exactly one frame (do not settle).
      await t.tap(find.byKey(const Key('complete_button')));
      await t.pump();

      // Button must be disabled while the slow future is pending.
      final btn = t.widget<ElevatedButton>(find.byKey(const Key('complete_button')));
      expect(btn.onPressed, isNull);

      // Drain the pending 5-second timer so no timer leaks past teardown.
      await t.pump(const Duration(seconds: 6));
      await t.pump();
    });

    testWidgets(
        'Unmark as Completed button is disabled while async update is in flight',
        (t) async {
      await t.pumpWidget(_wrapPushable(
        SessionDetailScreen(
          session: _session(isCompleted: true),
          sessionService: _SlowSessionService(),
        ),
      ));
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('complete_button')));
      await t.pump();

      final btn = t.widget<OutlinedButton>(find.byKey(const Key('complete_button')));
      expect(btn.onPressed, isNull);

      await t.pump(const Duration(seconds: 6));
      await t.pump();
    });
  });

  // ── unmark as completed ───────────────────────────────────────────────────
  group('SessionDetailScreen – unmark as completed', () {
    testWidgets('shows Unmark button when session is completed', (t) async {
      await t.pumpWidget(_wrap(
          SessionDetailScreen(
              session: _session(isCompleted: true),
              sessionService: _NoOpSessionService())));
      await t.pumpAndSettle();
      expect(find.text('Unmark as Completed'), findsOneWidget);
    });

    testWidgets('tapping Unmark shows snackbar and pops', (t) async {
      await t.pumpWidget(_wrapPushable(
          SessionDetailScreen(
              session: _session(isCompleted: true),
              sessionService: _NoOpSessionService())));
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      await t.tap(find.text('Unmark as Completed'));
      await t.pumpAndSettle();
      expect(find.text('Session marked as incomplete.'), findsOneWidget);
    });
  });
}
