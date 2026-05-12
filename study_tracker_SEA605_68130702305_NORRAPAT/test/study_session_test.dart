import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:study_tracker/models/study_session.dart';

void main() {
  final _date = DateTime(2024, 6, 1, 10, 0);

  StudySession _make({
    String id = 's1',
    String userId = 'user1',
    String subject = 'Math',
    int durationMinutes = 60,
    String notes = '',
    bool isCompleted = false,
  }) =>
      StudySession(
        id: id,
        userId: userId,
        subject: subject,
        durationMinutes: durationMinutes,
        date: _date,
        notes: notes,
        isCompleted: isCompleted,
        createdAt: _date,
      );

  // ── constructor ────────────────────────────────────────────────────────────
  group('constructor', () {
    test('sets all provided fields', () {
      final s = _make(notes: 'Good session', isCompleted: true);
      expect(s.id, 's1');
      expect(s.userId, 'user1');
      expect(s.subject, 'Math');
      expect(s.durationMinutes, 60);
      expect(s.notes, 'Good session');
      expect(s.isCompleted, true);
      expect(s.date, _date);
      expect(s.createdAt, _date);
    });

    test('notes defaults to empty string', () => expect(_make().notes, ''));
    test('isCompleted defaults to false', () => expect(_make().isCompleted, false));
  });

  // ── formattedDuration ──────────────────────────────────────────────────────
  group('formattedDuration', () {
    test('returns minutes only when under 60', () =>
        expect(_make(durationMinutes: 45).formattedDuration, '45m'));
    test('returns hours only when evenly divisible', () =>
        expect(_make(durationMinutes: 120).formattedDuration, '2h'));
    test('returns hours and minutes when both non-zero', () =>
        expect(_make(durationMinutes: 90).formattedDuration, '1h 30m'));
    test('returns 0m for zero duration', () =>
        expect(_make(durationMinutes: 0).formattedDuration, '0m'));
    test('returns 1h for exactly 60 minutes', () =>
        expect(_make(durationMinutes: 60).formattedDuration, '1h'));
    test('returns 1h 1m for 61 minutes', () =>
        expect(_make(durationMinutes: 61).formattedDuration, '1h 1m'));
  });

  // ── copyWith ───────────────────────────────────────────────────────────────
  group('copyWith', () {
    test('preserves unchanged fields', () {
      final copy = _make().copyWith(subject: 'Science');
      expect(copy.id, 's1');
      expect(copy.userId, 'user1');
      expect(copy.subject, 'Science');
      expect(copy.durationMinutes, 60);
    });

    test('all fields can be overridden independently', () {
      final copy = _make().copyWith(
        id: 'new',
        durationMinutes: 30,
        isCompleted: true,
        notes: 'updated',
      );
      expect(copy.id, 'new');
      expect(copy.durationMinutes, 30);
      expect(copy.isCompleted, true);
      expect(copy.notes, 'updated');
    });

    test('with no args returns equivalent object', () {
      final s = _make(notes: 'note');
      final copy = s.copyWith();
      expect(copy.id, s.id);
      expect(copy.subject, s.subject);
      expect(copy.notes, s.notes);
    });
  });

  // ── toFirestore ────────────────────────────────────────────────────────────
  group('toFirestore', () {
    test('contains all required keys', () {
      final map = _make().toFirestore();
      for (final key in [
        'userId', 'subject', 'durationMinutes',
        'date', 'notes', 'isCompleted', 'createdAt',
      ]) {
        expect(map.containsKey(key), true, reason: 'Missing key: $key');
      }
    });

    test('values match the source object', () {
      final map = _make(notes: 'note', isCompleted: true).toFirestore();
      expect(map['userId'], 'user1');
      expect(map['subject'], 'Math');
      expect(map['durationMinutes'], 60);
      expect(map['notes'], 'note');
      expect(map['isCompleted'], true);
    });

    test('does not include the document id', () {
      expect(_make().toFirestore().containsKey('id'), false);
    });
  });

  // ── fromFirestore ──────────────────────────────────────────────────────────
  group('fromFirestore', () {
    test('round-trips all fields correctly', () async {
      final fs = FakeFirebaseFirestore();
      final session = _make(notes: 'test note', isCompleted: true);
      final ref = await fs.collection('sessions').add(session.toFirestore());
      final doc = await ref.get();
      final restored = StudySession.fromFirestore(doc);

      expect(restored.userId, session.userId);
      expect(restored.subject, session.subject);
      expect(restored.durationMinutes, session.durationMinutes);
      expect(restored.notes, session.notes);
      expect(restored.isCompleted, session.isCompleted);
      expect(restored.date.year, session.date.year);
      expect(restored.date.month, session.date.month);
      expect(restored.date.day, session.date.day);
    });

    test('missing optional fields fall back to defaults', () async {
      final fs = FakeFirebaseFirestore();
      final ref = await fs.collection('sessions').add({
        'userId': 'u1',
        'subject': 'Physics',
        'durationMinutes': 30,
        'date': session_timestamp(_date),
        'createdAt': session_timestamp(_date),
      });
      final doc = await ref.get();
      final s = StudySession.fromFirestore(doc);
      expect(s.notes, '');
      expect(s.isCompleted, false);
    });
  });

  // ── equality & hashCode ────────────────────────────────────────────────────
  group('equality', () {
    test('equal when same id regardless of other fields', () {
      expect(_make(), equals(_make(subject: 'Different')));
    });

    test('not equal when different id', () {
      expect(_make(id: 'a'), isNot(equals(_make(id: 'b'))));
    });

    test('hashCode is based on id', () {
      expect(_make().hashCode, equals('s1'.hashCode));
    });
  });
}

// helper to build a Timestamp compatible value for FakeFirebaseFirestore
dynamic session_timestamp(DateTime dt) {
  // FakeFirebaseFirestore accepts DateTime directly in set/add
  return dt;
}
