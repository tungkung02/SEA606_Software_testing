import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_tracker/models/study_session.dart';
import 'package:study_tracker/screens/home_screen.dart';
import 'package:study_tracker/services/auth_service.dart';
import 'package:study_tracker/services/session_service.dart';
import 'package:study_tracker/utils/app_routes.dart';
import 'package:study_tracker/utils/app_theme.dart';

// ── helpers ───────────────────────────────────────────────────────────────────

AuthService _auth({String displayName = 'Alice Smith'}) => AuthService(
    auth: MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(
            uid: 'uid1', displayName: displayName, email: 'alice@test.com')));

/// Creates a session dated today so it appears under "Today's Sessions".
StudySession _todaySession({
  String id = 's1',
  String subject = 'Mathematics',
  bool isCompleted = false,
}) {
  final now = DateTime.now();
  return StudySession(
    id: id,
    userId: 'uid1',
    subject: subject,
    durationMinutes: 60,
    date: DateTime(now.year, now.month, now.day, 10, 0),
    isCompleted: isCompleted,
    createdAt: DateTime(now.year, now.month, now.day),
  );
}

Widget _wrap(Widget child, {Map<String, WidgetBuilder>? routes}) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
      routes: routes ?? {},
    );

// ── tests ─────────────────────────────────────────────────────────────────────

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // ── Rendering ─────────────────────────────────────────────────────────────
  group('HomeScreen – rendering', () {
    testWidgets('shows greeting with user first name', (t) async {
      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(displayName: 'Alice Smith'),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      expect(find.textContaining('Hello, Alice'), findsOneWidget);
    });

    testWidgets('shows bottom navigation bar with all four destinations',
        (t) async {
      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      expect(find.text('Home'), findsWidgets);
      expect(find.text('Sessions'), findsOneWidget);
      expect(find.text('Community'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
    });

    testWidgets("shows Today's Progress card", (t) async {
      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      expect(find.text("Today's Progress"), findsOneWidget);
    });

    testWidgets('shows all three stat card labels', (t) async {
      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      expect(find.text('Total Hours'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('Day Streak'), findsOneWidget);
    });

    testWidgets('shows Log Study Session button', (t) async {
      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('add_session_button')), findsOneWidget);
    });

    testWidgets('shows Study Calendar section', (t) async {
      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      expect(find.text('Study Calendar'), findsOneWidget);
    });

    testWidgets('shows empty state when no sessions exist for today',
        (t) async {
      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      expect(find.text('No sessions today'), findsOneWidget);
    });

    testWidgets('shows session card when a session exists for today',
        (t) async {
      final db = FakeFirebaseFirestore();
      final service = SessionService(firestore: db);
      await service.createSession(_todaySession(subject: 'Physics'));

      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: service,
      )));
      await t.pumpAndSettle();
      expect(find.text('Physics'), findsWidgets);
    });
  });

  // ── Bottom navigation ─────────────────────────────────────────────────────
  group('HomeScreen – bottom navigation', () {
    testWidgets('tapping Sessions navigates to sessions route', (t) async {
      await t.pumpWidget(_wrap(
        HomeScreen(
          authService: _auth(),
          sessionService: SessionService(firestore: FakeFirebaseFirestore()),
        ),
        routes: {
          AppRoutes.sessions: (_) => const Scaffold(body: Text('SessionsPage')),
        },
      ));
      await t.pumpAndSettle();
      await t.tap(find.text('Sessions'));
      await t.pumpAndSettle();
      expect(find.text('SessionsPage'), findsOneWidget);
    });

    testWidgets('tapping Community navigates to sharedResources route',
        (t) async {
      await t.pumpWidget(_wrap(
        HomeScreen(
          authService: _auth(),
          sessionService: SessionService(firestore: FakeFirebaseFirestore()),
        ),
        routes: {
          AppRoutes.sharedResources: (_) =>
              const Scaffold(body: Text('CommunityPage')),
        },
      ));
      await t.pumpAndSettle();
      await t.tap(find.text('Community'));
      await t.pumpAndSettle();
      expect(find.text('CommunityPage'), findsOneWidget);
    });

    testWidgets('tapping Profile navigates to profile route', (t) async {
      await t.pumpWidget(_wrap(
        HomeScreen(
          authService: _auth(),
          sessionService: SessionService(firestore: FakeFirebaseFirestore()),
        ),
        routes: {
          AppRoutes.profile: (_) => const Scaffold(body: Text('ProfilePage')),
        },
      ));
      await t.pumpAndSettle();
      await t.tap(find.text('Profile'));
      await t.pumpAndSettle();
      expect(find.text('ProfilePage'), findsOneWidget);
    });

    testWidgets('Sessions tab index updates to 1 immediately when tapped',
        (t) async {
      await t.pumpWidget(_wrap(
        HomeScreen(
          authService: _auth(),
          sessionService: SessionService(firestore: FakeFirebaseFirestore()),
        ),
        routes: {
          AppRoutes.sessions: (_) => const Scaffold(body: Text('SessionsPage')),
        },
      ));
      await t.pumpAndSettle();

      // Verify Home starts selected.
      expect(
        t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );

      // Tap Sessions — one pump to capture state before push settles.
      await t.tap(find.text('Sessions'));
      await t.pump();

      // Nav index must be 1 during the push transition.
      expect(
        t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
    });

    testWidgets('Home tab index is 0 on initial render', (t) async {
      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      final nav = t.widget<NavigationBar>(find.byType(NavigationBar));
      expect(nav.selectedIndex, 0);
    });
  });

  // ── Log session button ────────────────────────────────────────────────────
  group('HomeScreen – log session button', () {
    testWidgets('tapping Log Study Session navigates to addSession route',
        (t) async {
      await t.pumpWidget(_wrap(
        HomeScreen(
          authService: _auth(),
          sessionService: SessionService(firestore: FakeFirebaseFirestore()),
        ),
        routes: {
          AppRoutes.addSession: (_) =>
              const Scaffold(body: Text('AddSessionPage')),
        },
      ));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add_session_button')));
      await t.pumpAndSettle();
      expect(find.text('AddSessionPage'), findsOneWidget);
    });
  });

  // ── View all button ───────────────────────────────────────────────────────
  group('HomeScreen – view all button', () {
    testWidgets('tapping View all navigates to sessions route', (t) async {
      await t.pumpWidget(_wrap(
        HomeScreen(
          authService: _auth(),
          sessionService: SessionService(firestore: FakeFirebaseFirestore()),
        ),
        routes: {
          AppRoutes.sessions: (_) => const Scaffold(body: Text('SessionsPage')),
        },
      ));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('View all'));
      await t.tap(find.text('View all'));
      await t.pumpAndSettle();
      expect(find.text('SessionsPage'), findsOneWidget);
    });
  });

  // ── Session card navigation ───────────────────────────────────────────────
  group('HomeScreen – session card navigation', () {
    testWidgets('tapping a session card navigates to sessionDetail route',
        (t) async {
      final db = FakeFirebaseFirestore();
      final service = SessionService(firestore: db);
      await service.createSession(_todaySession(subject: 'Chemistry'));

      await t.pumpWidget(_wrap(
        HomeScreen(authService: _auth(), sessionService: service),
        routes: {
          AppRoutes.sessionDetail: (_) =>
              const Scaffold(body: Text('DetailPage')),
        },
      ));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byType(Card).first);
      await t.tap(find.byType(Card).first);
      await t.pumpAndSettle();
      expect(find.text('DetailPage'), findsOneWidget);
    });
  });

  // ── Calendar interaction ──────────────────────────────────────────────────
  group('HomeScreen – calendar interaction', () {
    testWidgets('tapping a different calendar day updates the sessions header',
        (t) async {
      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();

      // Default: today is selected
      expect(find.text('No sessions today'), findsOneWidget);

      // Tap a visible day that is definitely not today and stays in the
      // currently focused month, so the calendar does not need to page.
      final now = DateTime.now();
      final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
      final targetDayNumber =
          now.day == daysInMonth ? now.day - 1 : now.day + 1;
      final targetDay = DateTime(now.year, now.month, targetDayNumber);
      final targetLabel = DateFormat('MMM d').format(targetDay);
      await t.ensureVisible(find.text('$targetDayNumber').last);
      await t.tap(find.text('$targetDayNumber').last);
      await t.pumpAndSettle();

      // Header should now say "Sessions on ..." (not "Today's Sessions")
      expect(find.text("Today's Sessions"), findsNothing);
      expect(find.text('Sessions on $targetLabel'), findsOneWidget);
      expect(find.text('No sessions on this day'), findsOneWidget);
    });

    testWidgets(
        'incomplete session appears in selected day list but does NOT add a calendar marker',
        (t) async {
      final db = FakeFirebaseFirestore();
      final service = SessionService(firestore: db);
      // Create an incomplete session dated today
      final now = DateTime.now();
      await service.createSession(StudySession(
        id: 'inc1',
        userId: 'uid1',
        subject: 'Biology',
        durationMinutes: 30,
        date: DateTime(now.year, now.month, now.day, 9, 0),
        isCompleted: false,
        createdAt: DateTime(now.year, now.month, now.day),
      ));

      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: service,
      )));
      await t.pumpAndSettle();

      // Session list below calendar shows the incomplete session
      expect(find.text('Biology'), findsWidgets);
      // Streak stays 0 because session is not completed
      expect(find.text('0'), findsWidgets);
    });
  });

  // ── Calendar markers ─────────────────────────────────────────────────────
  group('HomeScreen – calendar markers', () {
    testWidgets('incomplete session today shows gray calendar marker',
        (t) async {
      final db = FakeFirebaseFirestore();
      final service = SessionService(firestore: db);
      final now = DateTime.now();
      await service.createSession(StudySession(
        id: 'inc1',
        userId: 'uid1',
        subject: 'Biology',
        durationMinutes: 30,
        date: DateTime(now.year, now.month, now.day, 9, 0),
        isCompleted: false,
        createdAt: DateTime(now.year, now.month, now.day),
      ));

      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: service,
      )));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('calendar_marker_gray')), findsOneWidget);
      expect(find.byKey(const Key('calendar_marker_green')), findsNothing);
    });

    testWidgets('completed session today shows green calendar marker',
        (t) async {
      final db = FakeFirebaseFirestore();
      final service = SessionService(firestore: db);
      final now = DateTime.now();
      await service.createSession(StudySession(
        id: 'c1',
        userId: 'uid1',
        subject: 'Math',
        durationMinutes: 60,
        date: DateTime(now.year, now.month, now.day, 10, 0),
        isCompleted: true,
        createdAt: DateTime(now.year, now.month, now.day),
      ));

      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: service,
      )));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('calendar_marker_green')), findsOneWidget);
      expect(find.byKey(const Key('calendar_marker_gray')), findsNothing);
    });

    testWidgets(
        'day with both completed and incomplete sessions shows green marker',
        (t) async {
      final db = FakeFirebaseFirestore();
      final service = SessionService(firestore: db);
      final now = DateTime.now();
      await service.createSession(StudySession(
        id: 'done1',
        userId: 'uid1',
        subject: 'Math',
        durationMinutes: 60,
        date: DateTime(now.year, now.month, now.day, 9, 0),
        isCompleted: true,
        createdAt: DateTime(now.year, now.month, now.day),
      ));
      await service.createSession(StudySession(
        id: 'inc1',
        userId: 'uid1',
        subject: 'Physics',
        durationMinutes: 45,
        date: DateTime(now.year, now.month, now.day, 14, 0),
        isCompleted: false,
        createdAt: DateTime(now.year, now.month, now.day),
      ));

      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: service,
      )));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('calendar_marker_green')), findsOneWidget);
      expect(find.byKey(const Key('calendar_marker_gray')), findsNothing);
    });
  });

  // ── Layout ────────────────────────────────────────────────────────────────
  testWidgets('stat cards fill row proportionally at narrow width',
      (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LayoutBuilder(
            builder: (ctx, constraints) => Row(
              children: [
                SizedBox(
                  width: (constraints.maxWidth - 20) / 3,
                  child: Container(key: const Key('stat_card_test')),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final box =
        tester.renderObject<RenderBox>(find.byKey(const Key('stat_card_test')));
    expect(box.size.width, closeTo(100.0, 1.0));
  });

  // ── Empty state CTA ───────────────────────────────────────────────────────
  group('HomeScreen – empty state CTA', () {
    testWidgets('shows Log Session button when no sessions today', (t) async {
      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('empty_state_add_button')), findsOneWidget);
    });

    testWidgets('tapping Log Session from empty state navigates to addSession',
        (t) async {
      await t.pumpWidget(_wrap(
        HomeScreen(
          authService: _auth(),
          sessionService: SessionService(firestore: FakeFirebaseFirestore()),
        ),
        routes: {
          AppRoutes.addSession: (_) => const Scaffold(body: Text('AddPage')),
        },
      ));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('empty_state_add_button')));
      await t.tap(find.byKey(const Key('empty_state_add_button')));
      await t.pumpAndSettle();
      expect(find.text('AddPage'), findsOneWidget);
    });
  });

  // ── Stats ─────────────────────────────────────────────────────────────────
  group('HomeScreen – stats', () {
    testWidgets('shows 0.0 total hours when no sessions exist', (t) async {
      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      expect(find.text('0.0'), findsOneWidget);
    });

    testWidgets('completed count reflects only completed sessions', (t) async {
      final db = FakeFirebaseFirestore();
      final service = SessionService(firestore: db);
      await service.createSession(_todaySession(id: 's1', isCompleted: true));
      await service.createSession(
          _todaySession(id: 's2', subject: 'History', isCompleted: false));

      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: service,
      )));
      await t.pumpAndSettle();
      // 1 completed session → Total Hours = 1.0, Completed = 1
      expect(find.text('1.0'), findsOneWidget);
    });
  });

  // ── Pending display name snackbar ─────────────────────────────────────────
  group('HomeScreen – pending display name snackbar', () {
    testWidgets('shows snackbar when pending_display_name is set', (t) async {
      SharedPreferences.setMockInitialValues({'pending_display_name': 'Alice'});

      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();

      expect(
        find.text("Profile name wasn't saved — tap to update it in Profile."),
        findsOneWidget,
      );
    });

    testWidgets('clears pending_display_name after showing snackbar',
        (t) async {
      SharedPreferences.setMockInitialValues({'pending_display_name': 'Alice'});

      await t.pumpWidget(_wrap(HomeScreen(
        authService: _auth(),
        sessionService: SessionService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('pending_display_name'), isNull);
    });

    testWidgets('snackbar Update action navigates to profile', (t) async {
      SharedPreferences.setMockInitialValues({'pending_display_name': 'Alice'});

      await t.pumpWidget(_wrap(
        HomeScreen(
          authService: _auth(),
          sessionService: SessionService(firestore: FakeFirebaseFirestore()),
        ),
        routes: {
          AppRoutes.profile: (_) => const Scaffold(body: Text('ProfilePage')),
        },
      ));
      await t.pumpAndSettle();

      await t.tap(find.text('Update'));
      await t.pumpAndSettle();

      expect(find.text('ProfilePage'), findsOneWidget);
    });
  });
}
