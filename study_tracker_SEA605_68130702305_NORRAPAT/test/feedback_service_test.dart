import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:study_tracker/services/feedback_service.dart';

// ignore: must_be_immutable
class _ThrowingFirestore extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      throw Exception('Firestore unavailable');
}

void main() {
  late FakeFirebaseFirestore fakeFs;
  late FeedbackService service;

  setUp(() {
    fakeFs = FakeFirebaseFirestore();
    service = FeedbackService(firestore: fakeFs);
  });

  // ── submitFeedback ─────────────────────────────────────────────────────────
  group('submitFeedback', () {
    test('creates a document in the feedback collection', () async {
      await service.submitFeedback(
        userId: 'user1',
        userEmail: 'user@test.com',
        type: 'Bug Report',
        message: 'Something is broken.',
      );
      final snap = await fakeFs.collection('feedback').get();
      expect(snap.docs.length, 1);
    });

    test('document contains all required fields', () async {
      await service.submitFeedback(
        userId: 'user1',
        userEmail: 'user@test.com',
        type: 'Suggestion',
        message: 'Add dark mode',
      );
      final data = (await fakeFs.collection('feedback').get()).docs.first.data();
      expect(data['userId'], 'user1');
      expect(data['userEmail'], 'user@test.com');
      expect(data['type'], 'Suggestion');
      expect(data['message'], 'Add dark mode');
      expect(data['createdAt'], isNotNull);
    });

    test('trims whitespace from message before saving', () async {
      await service.submitFeedback(
        userId: 'user1',
        userEmail: 'user@test.com',
        type: 'General Comment',
        message: '  hello world  ',
      );
      final data = (await fakeFs.collection('feedback').get()).docs.first.data();
      expect(data['message'], 'hello world');
    });

    test('multiple submissions are stored as separate documents', () async {
      await service.submitFeedback(
          userId: 'u1', userEmail: 'a@a.com', type: 'Bug Report', message: 'Bug 1');
      await service.submitFeedback(
          userId: 'u2', userEmail: 'b@b.com', type: 'Suggestion', message: 'Idea 1');
      final snap = await fakeFs.collection('feedback').get();
      expect(snap.docs.length, 2);
    });

    test('stores userId and userEmail from different users independently', () async {
      await service.submitFeedback(
          userId: 'u1', userEmail: 'alice@test.com', type: 'General Comment', message: 'Hello');
      await service.submitFeedback(
          userId: 'u2', userEmail: 'bob@test.com', type: 'Bug Report', message: 'Bug');

      final docs = (await fakeFs.collection('feedback').get()).docs;
      final emails = docs.map((d) => d.data()['userEmail'] as String).toSet();
      expect(emails, containsAll(['alice@test.com', 'bob@test.com']));
    });

    test('all four feedback types are accepted', () async {
      for (final type in ['General Comment', 'Bug Report', 'Feature Request', 'Other']) {
        await service.submitFeedback(
          userId: 'u1',
          userEmail: 'u@test.com',
          type: type,
          message: 'Test message for $type',
        );
      }
      final snap = await fakeFs.collection('feedback').get();
      expect(snap.docs.length, 4);
      final types = snap.docs.map((d) => d.data()['type'] as String).toSet();
      expect(types,
          containsAll(['General Comment', 'Bug Report', 'Feature Request', 'Other']));
    });
  });

  // ── error handling ─────────────────────────────────────────────────────────
  group('error handling', () {
    test('submitFeedback wraps Firestore error as Exception', () async {
      final s = FeedbackService(firestore: _ThrowingFirestore());
      await expectLater(
        s.submitFeedback(
            userId: 'u1', userEmail: 'u@t.com', type: 'Bug', message: 'test'),
        throwsA(isA<Exception>().having((e) => e.toString(), 'message',
            contains('Failed to submit feedback'))),
      );
    });
  });
}
