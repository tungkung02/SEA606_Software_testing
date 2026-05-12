import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:study_tracker/models/study_session.dart';
import 'package:study_tracker/services/session_service.dart';

// ignore: must_be_immutable
class _ThrowingFirestore extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      throw Exception('Firestore unavailable');
}

void main() {
  late FakeFirebaseFirestore fakeFs;
  late SessionService service;

  final _date = DateTime(2024, 6, 1, 10, 0);

  StudySession _make({
    String id = 'tmp',
    String userId = 'user-1',
    String subject = 'Physics',
    int durationMinutes = 60,
    DateTime? date,
  }) =>
      StudySession(
        id: id,
        userId: userId,
        subject: subject,
        durationMinutes: durationMinutes,
        date: date ?? _date,
        notes: 'Chapter 4',
        createdAt: _date,
      );

  setUp(() {
    fakeFs = FakeFirebaseFirestore();
    service = SessionService(firestore: fakeFs);
  });

  // ── createSession ──────────────────────────────────────────────────────────
  group('createSession', () {
    test('returns session with a Firestore-generated id', () async {
      final created = await service.createSession(_make());
      expect(created.id, isNotEmpty);
      expect(created.id, isNot('tmp'));
      expect(created.subject, 'Physics');
    });

    test('document exists in Firestore after creation', () async {
      final created = await service.createSession(_make(subject: 'Chemistry'));
      final doc = await fakeFs.collection('study_sessions').doc(created.id).get();
      expect(doc.exists, true);
      expect(doc['subject'], 'Chemistry');
      expect(doc['userId'], 'user-1');
    });
  });

  // ── getSession ─────────────────────────────────────────────────────────────
  group('getSession', () {
    test('returns correct session by id', () async {
      final created = await service.createSession(_make(subject: 'Biology'));
      final fetched = await service.getSession(created.id);
      expect(fetched, isNotNull);
      expect(fetched!.subject, 'Biology');
      expect(fetched.userId, 'user-1');
    });

    test('returns null for non-existent id', () async {
      expect(await service.getSession('does-not-exist'), isNull);
    });
  });

  // ── updateSession ──────────────────────────────────────────────────────────
  group('updateSession', () {
    test('updates subject and duration in Firestore', () async {
      final created = await service.createSession(_make());
      await service.updateSession(
          created.copyWith(subject: 'Advanced Physics', durationMinutes: 90));
      final fetched = await service.getSession(created.id);
      expect(fetched!.subject, 'Advanced Physics');
      expect(fetched.durationMinutes, 90);
    });

    test('updates isCompleted flag', () async {
      final created = await service.createSession(_make());
      await service.updateSession(created.copyWith(isCompleted: true));
      final fetched = await service.getSession(created.id);
      expect(fetched!.isCompleted, true);
    });
  });

  // ── deleteSession ──────────────────────────────────────────────────────────
  group('deleteSession', () {
    test('removes document from Firestore', () async {
      final created = await service.createSession(_make());
      await service.deleteSession(created.id);
      expect(await service.getSession(created.id), isNull);
    });

    test('document no longer exists after deletion', () async {
      final created = await service.createSession(_make());
      await service.deleteSession(created.id);
      final doc = await fakeFs.collection('study_sessions').doc(created.id).get();
      expect(doc.exists, false);
    });
  });

  // ── getSessionsStream ──────────────────────────────────────────────────────
  group('getSessionsStream', () {
    test('returns only sessions belonging to the given userId', () async {
      await service.createSession(_make(userId: 'user-1', subject: 'Math'));
      await service.createSession(_make(userId: 'user-1', subject: 'Science'));
      await service.createSession(_make(userId: 'user-2', subject: 'History'));

      final sessions = await service.getSessionsStream('user-1').first;
      expect(sessions.length, 2);
      expect(sessions.every((s) => s.userId == 'user-1'), true);
    });

    test('returns empty list when user has no sessions', () async {
      expect(await service.getSessionsStream('nobody').first, isEmpty);
    });

    test('reflects newly created session immediately', () async {
      final stream = service.getSessionsStream('user-1');
      await service.createSession(_make());
      final sessions = await stream.first;
      expect(sessions.isNotEmpty, true);
    });
  });

  // ── getTodaySessionsStream ─────────────────────────────────────────────────
  group('getTodaySessionsStream', () {
    test('returns sessions dated today', () async {
      final today = DateTime.now();
      await service.createSession(_make(date: today));
      final sessions = await service.getTodaySessionsStream('user-1').first;
      expect(sessions.isNotEmpty, true);
    });

    test('does not return sessions from other users', () async {
      final today = DateTime.now();
      await service.createSession(_make(userId: 'user-2', date: today));
      final sessions = await service.getTodaySessionsStream('user-1').first;
      expect(sessions, isEmpty);
    });
  });

  // ── getTotalMinutes ────────────────────────────────────────────────────────
  group('getTotalMinutes', () {
    test('returns 0 when user has no sessions', () async {
      expect(await service.getTotalMinutes('nobody'), 0);
    });

    test('sums durationMinutes for all sessions of a user', () async {
      await service.createSession(_make(id: 'a', durationMinutes: 60));
      await service.createSession(_make(id: 'b', durationMinutes: 45));
      await service.createSession(_make(id: 'c', durationMinutes: 30));
      expect(await service.getTotalMinutes('user-1'), 135);
    });

    test('excludes other users sessions from the total', () async {
      await service.createSession(_make(userId: 'user-1', durationMinutes: 60));
      await service.createSession(_make(userId: 'user-2', durationMinutes: 999));
      expect(await service.getTotalMinutes('user-1'), 60);
    });
  });

  // ── calcStreak ─────────────────────────────────────────────────────────────
  group('calcStreak', () {
    StudySession _completed({required DateTime date}) => StudySession(
          id: 'x',
          userId: 'u',
          subject: 'Math',
          durationMinutes: 60,
          date: date,
          isCompleted: true,
          createdAt: date,
        );

    test('returns 0 for empty list', () {
      expect(SessionService.calcStreak([]), 0);
    });

    test('returns 1 when only today has a completed session', () {
      final today = DateTime.now();
      expect(SessionService.calcStreak([_completed(date: today)]), 1);
    });

    test('returns 2 when today and yesterday both have completed sessions', () {
      final today = DateTime.now();
      final yesterday = today.subtract(const Duration(days: 1));
      expect(
        SessionService.calcStreak([
          _completed(date: today),
          _completed(date: yesterday),
        ]),
        2,
      );
    });

    test('streak breaks when a day in the middle is missing', () {
      final today = DateTime.now();
      final twoDaysAgo = today.subtract(const Duration(days: 2));
      // today + two days ago but NOT yesterday — streak should be 1
      expect(
        SessionService.calcStreak([
          _completed(date: today),
          _completed(date: twoDaysAgo),
        ]),
        1,
      );
    });

    test('counts from yesterday when today has no completed session', () {
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final twoDaysAgo = DateTime.now().subtract(const Duration(days: 2));
      expect(
        SessionService.calcStreak([
          _completed(date: yesterday),
          _completed(date: twoDaysAgo),
        ]),
        2,
      );
    });

    test('multiple sessions on the same day count as one streak day', () {
      final today = DateTime.now();
      expect(
        SessionService.calcStreak([
          _completed(date: today.copyWith(hour: 9)),
          _completed(date: today.copyWith(hour: 14)),
        ]),
        1,
      );
    });
  });

  // ── error handling ─────────────────────────────────────────────────────────
  group('error handling', () {
    test('createSession wraps Firestore error as Exception', () async {
      final s = SessionService(firestore: _ThrowingFirestore());
      await expectLater(
        s.createSession(_make()),
        throwsA(isA<Exception>().having(
            (e) => e.toString(), 'message', contains('Failed to create session'))),
      );
    });

    test('getSession wraps Firestore error as Exception', () async {
      final s = SessionService(firestore: _ThrowingFirestore());
      await expectLater(
        s.getSession('any-id'),
        throwsA(isA<Exception>().having(
            (e) => e.toString(), 'message', contains('Failed to fetch session'))),
      );
    });

    test('updateSession wraps Firestore error as Exception', () async {
      final s = SessionService(firestore: _ThrowingFirestore());
      await expectLater(
        s.updateSession(_make()),
        throwsA(isA<Exception>().having(
            (e) => e.toString(), 'message', contains('Failed to update session'))),
      );
    });

    test('deleteSession wraps Firestore error as Exception', () async {
      final s = SessionService(firestore: _ThrowingFirestore());
      await expectLater(
        s.deleteSession('any-id'),
        throwsA(isA<Exception>().having(
            (e) => e.toString(), 'message', contains('Failed to delete session'))),
      );
    });
  });
}
