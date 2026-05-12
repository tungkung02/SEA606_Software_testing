import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_tracker/models/shared_resource.dart';
import 'package:study_tracker/screens/shared_resources_screen.dart';
import 'package:study_tracker/services/auth_service.dart';
import 'package:study_tracker/services/shared_resource_service.dart';
import 'package:study_tracker/utils/app_theme.dart';

// ── test doubles ──────────────────────────────────────────────────────────────

class _ErrorResourceService extends SharedResourceService {
  _ErrorResourceService() : super(firestore: FakeFirebaseFirestore());

  @override
  Stream<List<SharedResource>> getResourcesStream() =>
      Stream.error(Exception('connection error'));
}

class _FailingCreateService extends SharedResourceService {
  _FailingCreateService() : super(firestore: FakeFirebaseFirestore());

  @override
  Future<SharedResource> createResource(SharedResource resource) async {
    throw Exception('Firestore unavailable');
  }
}

// ── helpers ───────────────────────────────────────────────────────────────────

AuthService _auth({String uid = 'uid1', String displayName = 'Alice'}) =>
    AuthService(
        auth: MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(
                uid: uid, email: 'alice@test.com', displayName: displayName)));

SharedResource _resource({String authorId = 'uid1'}) => SharedResource(
      id: 'res1',
      authorId: authorId,
      authorName: 'Alice',
      title: 'Flutter Tips',
      content: 'Use const constructors for performance.',
      subject: 'Flutter',
      createdAt: DateTime(2024, 3, 1),
    );

Widget _wrap(Widget child) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
    );

/// Creates a service pre-populated with [resource].
Future<SharedResourceService> _serviceWith(SharedResource resource) async {
  final service = SharedResourceService(firestore: FakeFirebaseFirestore());
  await service.createResource(resource);
  return service;
}

void useTallScreen(WidgetTester t) {
  t.view.physicalSize = const Size(800, 1400);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
}

// ── tests ─────────────────────────────────────────────────────────────────────

void main() {
  // ── Error state ───────────────────────────────────────────────────────────
  group('SharedResourcesScreen – error state', () {
    testWidgets('stream error shows error text', (t) async {
      await t.pumpWidget(_wrap(SharedResourcesScreen(
        authService: _auth(),
        sharedResourceService: _ErrorResourceService(),
      )));
      await t.pumpAndSettle();
      expect(find.text('Error loading resources'), findsOneWidget);
    });
  });

  // ── Owner controls ────────────────────────────────────────────────────────
  group('SharedResourcesScreen – owner controls', () {
    testWidgets('owner card shows edit and delete buttons', (t) async {
      final service = await _serviceWith(_resource(authorId: 'uid1'));
      await t.pumpWidget(_wrap(SharedResourcesScreen(
        authService: _auth(uid: 'uid1'),
        sharedResourceService: service,
      )));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('edit_resource_button')), findsOneWidget);
      expect(find.byKey(const Key('delete_resource_button')), findsOneWidget);
    });

    testWidgets('non-owner card does not show edit or delete buttons', (t) async {
      final service = await _serviceWith(_resource(authorId: 'other_uid'));
      await t.pumpWidget(_wrap(SharedResourcesScreen(
        authService: _auth(uid: 'uid1'),
        sharedResourceService: service,
      )));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('edit_resource_button')), findsNothing);
      expect(find.byKey(const Key('delete_resource_button')), findsNothing);
    });
  });

  // ── Add resource form ─────────────────────────────────────────────────────
  group('SharedResourcesScreen – add resource form', () {
    testWidgets('tapping add_resource_button opens the share form', (t) async {
      useTallScreen(t);
      await t.pumpWidget(_wrap(SharedResourcesScreen(
        authService: _auth(),
        sharedResourceService: SharedResourceService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add_resource_button')));
      await t.pumpAndSettle();
      expect(find.text('Share a Resource'), findsOneWidget);
    });

    testWidgets('empty title shows validation error', (t) async {
      useTallScreen(t);
      await t.pumpWidget(_wrap(SharedResourcesScreen(
        authService: _auth(),
        sharedResourceService: SharedResourceService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add_resource_button')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('save_resource_button')));
      await t.pump();
      expect(find.text('Please enter a title'), findsOneWidget);
    });

    testWidgets('empty subject shows validation error', (t) async {
      useTallScreen(t);
      await t.pumpWidget(_wrap(SharedResourcesScreen(
        authService: _auth(),
        sharedResourceService: SharedResourceService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add_resource_button')));
      await t.pumpAndSettle();
      await t.enterText(
          find.byKey(const Key('resource_title_field')), 'My Title');
      await t.pump();
      await t.tap(find.byKey(const Key('save_resource_button')));
      await t.pump();
      expect(find.text('Please enter a subject'), findsOneWidget);
    });

    testWidgets('empty content shows validation error', (t) async {
      useTallScreen(t);
      await t.pumpWidget(_wrap(SharedResourcesScreen(
        authService: _auth(),
        sharedResourceService: SharedResourceService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add_resource_button')));
      await t.pumpAndSettle();
      await t.enterText(
          find.byKey(const Key('resource_title_field')), 'My Title');
      await t.enterText(
          find.byKey(const Key('resource_subject_field')), 'Math');
      await t.pump();
      await t.tap(find.byKey(const Key('save_resource_button')));
      await t.pump();
      expect(find.text('Please enter content'), findsOneWidget);
    });

    testWidgets('valid form saves resource and closes the sheet', (t) async {
      useTallScreen(t);
      await t.pumpWidget(_wrap(SharedResourcesScreen(
        authService: _auth(displayName: 'Alice'),
        sharedResourceService: SharedResourceService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add_resource_button')));
      await t.pumpAndSettle();
      await t.enterText(
          find.byKey(const Key('resource_title_field')), 'Flutter Performance');
      await t.enterText(
          find.byKey(const Key('resource_subject_field')), 'Flutter');
      await t.enterText(
          find.byKey(const Key('resource_content_field')), 'Use const widgets!');
      await t.pump();
      await t.tap(find.byKey(const Key('save_resource_button')));
      await t.pumpAndSettle();
      expect(find.text('Share a Resource'), findsNothing);
    });

    testWidgets('service failure shows inline error in form', (t) async {
      useTallScreen(t);
      await t.pumpWidget(_wrap(SharedResourcesScreen(
        authService: _auth(),
        sharedResourceService: _FailingCreateService(),
      )));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('add_resource_button')));
      await t.pumpAndSettle();
      await t.enterText(
          find.byKey(const Key('resource_title_field')), 'Flutter Performance');
      await t.enterText(
          find.byKey(const Key('resource_subject_field')), 'Flutter');
      await t.enterText(
          find.byKey(const Key('resource_content_field')), 'Use const widgets!');
      await t.pump();
      await t.tap(find.byKey(const Key('save_resource_button')));
      await t.pumpAndSettle();
      expect(find.textContaining('Failed to save'), findsOneWidget);
    });
  });

  // ── Edit resource form ────────────────────────────────────────────────────
  group('SharedResourcesScreen – edit resource form', () {
    testWidgets('tapping edit button opens pre-filled edit form', (t) async {
      useTallScreen(t);
      final service = await _serviceWith(_resource());
      await t.pumpWidget(_wrap(SharedResourcesScreen(
        authService: _auth(uid: 'uid1'),
        sharedResourceService: service,
      )));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('edit_resource_button')));
      await t.pumpAndSettle();
      expect(find.text('Edit Resource'), findsOneWidget);
      expect(find.text('Flutter Tips'), findsWidgets);
    });
  });

  // ── Delete dialog ─────────────────────────────────────────────────────────
  group('SharedResourcesScreen – delete dialog', () {
    testWidgets('tapping delete button opens confirmation dialog', (t) async {
      final service = await _serviceWith(_resource());
      await t.pumpWidget(_wrap(SharedResourcesScreen(
        authService: _auth(uid: 'uid1'),
        sharedResourceService: service,
      )));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('delete_resource_button')));
      await t.pumpAndSettle();
      expect(find.text('Delete Resource'), findsOneWidget);
    });

    testWidgets('confirming delete shows "Resource deleted" snackbar', (t) async {
      final service = await _serviceWith(_resource());
      await t.pumpWidget(_wrap(SharedResourcesScreen(
        authService: _auth(uid: 'uid1'),
        sharedResourceService: service,
      )));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('delete_resource_button')));
      await t.pumpAndSettle();
      await t.tap(find.text('Delete'));
      await t.pumpAndSettle();
      expect(find.text('Resource deleted'), findsOneWidget);
    });

    testWidgets('cancelling delete keeps the resource visible', (t) async {
      final service = await _serviceWith(_resource());
      await t.pumpWidget(_wrap(SharedResourcesScreen(
        authService: _auth(uid: 'uid1'),
        sharedResourceService: service,
      )));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('delete_resource_button')));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(find.text('Flutter Tips'), findsOneWidget);
    });
  });

  // ── Empty state ───────────────────────────────────────────────────────────
  group('SharedResourcesScreen – empty state', () {
    testWidgets('Share Resource button in empty state opens the add form',
        (t) async {
      useTallScreen(t);
      await t.pumpWidget(_wrap(SharedResourcesScreen(
        authService: _auth(),
        sharedResourceService:
            SharedResourceService(firestore: FakeFirebaseFirestore()),
      )));
      await t.pumpAndSettle();
      await t.tap(find.text('Share Resource'));
      await t.pumpAndSettle();
      expect(find.text('Share a Resource'), findsOneWidget);
    });
  });
}
