import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:study_tracker/models/shared_resource.dart';
import 'package:study_tracker/services/shared_resource_service.dart';

// ignore: must_be_immutable
class _ThrowingFirestore extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      throw Exception('Firestore unavailable');
}

void main() {
  late FakeFirebaseFirestore fakeFs;
  late SharedResourceService service;

  final _date = DateTime(2024, 5, 1);

  SharedResource _make({
    String id = 'tmp',
    String authorId = 'u1',
    String authorName = 'Alice',
    String title = 'Pomodoro Tip',
    String content = '25 min focus blocks.',
    String subject = 'Productivity',
  }) =>
      SharedResource(
        id: id,
        authorId: authorId,
        authorName: authorName,
        title: title,
        content: content,
        subject: subject,
        createdAt: _date,
      );

  setUp(() {
    fakeFs = FakeFirebaseFirestore();
    service = SharedResourceService(firestore: fakeFs);
  });

  // ── createResource ─────────────────────────────────────────────────────────
  group('createResource', () {
    test('returns resource with a Firestore-generated id', () async {
      final created = await service.createResource(_make());
      expect(created.id, isNotEmpty);
      expect(created.id, isNot('tmp'));
      expect(created.title, 'Pomodoro Tip');
    });

    test('document exists in Firestore after creation', () async {
      final created = await service.createResource(_make(title: 'My Notes'));
      final doc = await fakeFs
          .collection('shared_resources')
          .doc(created.id)
          .get();
      expect(doc.exists, true);
      expect(doc['title'], 'My Notes');
      expect(doc['authorId'], 'u1');
    });
  });

  // ── getResource ────────────────────────────────────────────────────────────
  group('getResource', () {
    test('returns correct resource by id', () async {
      final created = await service.createResource(_make(subject: 'Science'));
      final fetched = await service.getResource(created.id);
      expect(fetched, isNotNull);
      expect(fetched!.subject, 'Science');
      expect(fetched.authorName, 'Alice');
    });

    test('returns null for non-existent id', () async {
      expect(await service.getResource('missing'), isNull);
    });
  });

  // ── updateResource ─────────────────────────────────────────────────────────
  group('updateResource', () {
    test('updates title and content', () async {
      final created = await service.createResource(_make());
      await service.updateResource(
          created.copyWith(title: 'Updated Title', content: 'New content.'));
      final fetched = await service.getResource(created.id);
      expect(fetched!.title, 'Updated Title');
      expect(fetched.content, 'New content.');
    });

    test('preserves unchanged fields', () async {
      final created = await service.createResource(_make());
      await service.updateResource(created.copyWith(title: 'Updated'));
      final fetched = await service.getResource(created.id);
      expect(fetched!.authorName, 'Alice');
      expect(fetched.subject, 'Productivity');
    });
  });

  // ── deleteResource ─────────────────────────────────────────────────────────
  group('deleteResource', () {
    test('removes document from Firestore', () async {
      final created = await service.createResource(_make());
      await service.deleteResource(created.id);
      expect(await service.getResource(created.id), isNull);
    });

    test('document no longer exists after deletion', () async {
      final created = await service.createResource(_make());
      await service.deleteResource(created.id);
      final doc = await fakeFs
          .collection('shared_resources')
          .doc(created.id)
          .get();
      expect(doc.exists, false);
    });
  });

  // ── getResourcesStream ─────────────────────────────────────────────────────
  group('getResourcesStream', () {
    test('returns all resources from all users', () async {
      await service.createResource(_make(authorId: 'u1', title: 'A'));
      await service.createResource(_make(authorId: 'u2', title: 'B'));
      final resources = await service.getResourcesStream().first;
      expect(resources.length, 2);
      final authorIds = resources.map((r) => r.authorId).toSet();
      expect(authorIds, containsAll(['u1', 'u2']));
    });

    test('returns empty list when no resources exist', () async {
      expect(await service.getResourcesStream().first, isEmpty);
    });

    test('reflects newly created resource immediately', () async {
      final stream = service.getResourcesStream();
      await service.createResource(_make());
      expect(await stream.first, isNotEmpty);
    });
  });

  // ── getResourcesBySubject ──────────────────────────────────────────────────
  group('getResourcesBySubject', () {
    test('returns only resources matching the subject', () async {
      await service.createResource(_make(title: 'Math A', subject: 'Math'));
      await service.createResource(_make(title: 'Sci A', subject: 'Science'));
      await service.createResource(_make(title: 'Math B', subject: 'Math'));

      final resources = await service.getResourcesBySubject('Math').first;
      expect(resources.length, 2);
      expect(resources.every((r) => r.subject == 'Math'), true);
    });

    test('returns empty list when no resources match the subject', () async {
      await service.createResource(_make(subject: 'Math'));
      final resources = await service.getResourcesBySubject('Biology').first;
      expect(resources, isEmpty);
    });
  });

  // ── error handling ─────────────────────────────────────────────────────────
  group('error handling', () {
    test('createResource wraps Firestore error as Exception', () async {
      final s = SharedResourceService(firestore: _ThrowingFirestore());
      await expectLater(
        s.createResource(_make()),
        throwsA(isA<Exception>().having((e) => e.toString(), 'message',
            contains('Failed to create resource'))),
      );
    });

    test('getResource wraps Firestore error as Exception', () async {
      final s = SharedResourceService(firestore: _ThrowingFirestore());
      await expectLater(
        s.getResource('any-id'),
        throwsA(isA<Exception>().having((e) => e.toString(), 'message',
            contains('Failed to fetch resource'))),
      );
    });

    test('updateResource wraps Firestore error as Exception', () async {
      final s = SharedResourceService(firestore: _ThrowingFirestore());
      await expectLater(
        s.updateResource(_make()),
        throwsA(isA<Exception>().having((e) => e.toString(), 'message',
            contains('Failed to update resource'))),
      );
    });

    test('deleteResource wraps Firestore error as Exception', () async {
      final s = SharedResourceService(firestore: _ThrowingFirestore());
      await expectLater(
        s.deleteResource('any-id'),
        throwsA(isA<Exception>().having((e) => e.toString(), 'message',
            contains('Failed to delete resource'))),
      );
    });
  });
}
