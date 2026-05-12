import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:study_tracker/models/shared_resource.dart';

void main() {
  final _date = DateTime(2024, 5, 1);

  SharedResource _make({
    String id = 'r1',
    String authorId = 'u1',
    String authorName = 'Alice',
    String title = 'Pomodoro Technique',
    String content = 'Study 25 min, rest 5 min.',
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

  // ── constructor ────────────────────────────────────────────────────────────
  group('constructor', () {
    test('sets all provided fields', () {
      final r = _make();
      expect(r.id, 'r1');
      expect(r.authorId, 'u1');
      expect(r.authorName, 'Alice');
      expect(r.title, 'Pomodoro Technique');
      expect(r.content, 'Study 25 min, rest 5 min.');
      expect(r.subject, 'Productivity');
      expect(r.createdAt, _date);
    });
  });

  // ── copyWith ───────────────────────────────────────────────────────────────
  group('copyWith', () {
    test('updates only title, preserves rest', () {
      final copy = _make().copyWith(title: 'New Title');
      expect(copy.title, 'New Title');
      expect(copy.authorId, 'u1');
      expect(copy.content, 'Study 25 min, rest 5 min.');
    });

    test('updates only subject', () {
      final copy = _make().copyWith(subject: 'Mathematics');
      expect(copy.subject, 'Mathematics');
      expect(copy.title, 'Pomodoro Technique');
    });

    test('all fields can be overridden', () {
      final copy = _make().copyWith(
        id: 'r2',
        authorId: 'u2',
        authorName: 'Bob',
        content: 'New content',
      );
      expect(copy.id, 'r2');
      expect(copy.authorId, 'u2');
      expect(copy.authorName, 'Bob');
      expect(copy.content, 'New content');
    });

    test('with no args returns equivalent object', () {
      final r = _make();
      final copy = r.copyWith();
      expect(copy.id, r.id);
      expect(copy.authorName, r.authorName);
      expect(copy.subject, r.subject);
    });
  });

  // ── toFirestore ────────────────────────────────────────────────────────────
  group('toFirestore', () {
    test('contains all required keys', () {
      final map = _make().toFirestore();
      for (final key in [
        'authorId', 'authorName', 'title', 'content', 'subject', 'createdAt',
      ]) {
        expect(map.containsKey(key), true, reason: 'Missing key: $key');
      }
    });

    test('values match the source object', () {
      final map = _make().toFirestore();
      expect(map['authorId'], 'u1');
      expect(map['authorName'], 'Alice');
      expect(map['title'], 'Pomodoro Technique');
      expect(map['content'], 'Study 25 min, rest 5 min.');
      expect(map['subject'], 'Productivity');
    });

    test('does not include the document id', () {
      expect(_make().toFirestore().containsKey('id'), false);
    });
  });

  // ── fromFirestore ──────────────────────────────────────────────────────────
  group('fromFirestore', () {
    test('round-trips all fields correctly', () async {
      final fs = FakeFirebaseFirestore();
      final r = _make();
      final ref = await fs.collection('resources').add(r.toFirestore());
      final doc = await ref.get();
      final restored = SharedResource.fromFirestore(doc);

      expect(restored.authorId, r.authorId);
      expect(restored.authorName, r.authorName);
      expect(restored.title, r.title);
      expect(restored.content, r.content);
      expect(restored.subject, r.subject);
    });

    test('missing optional fields fall back to defaults', () async {
      final fs = FakeFirebaseFirestore();
      final ref = await fs.collection('resources').add({
        'authorId': '',
        'title': '',
        'content': '',
        'subject': '',
        'createdAt': _date,
      });
      final doc = await ref.get();
      final r = SharedResource.fromFirestore(doc);
      expect(r.authorName, 'Anonymous');
    });
  });

  // ── equality & hashCode ────────────────────────────────────────────────────
  group('equality', () {
    test('equal when same id regardless of other fields', () {
      expect(_make(), equals(_make(title: 'Different')));
    });

    test('not equal when different id', () {
      expect(_make(id: 'r1'), isNot(equals(_make(id: 'r2'))));
    });

    test('hashCode is based on id', () {
      expect(_make().hashCode, equals('r1'.hashCode));
    });
  });
}
