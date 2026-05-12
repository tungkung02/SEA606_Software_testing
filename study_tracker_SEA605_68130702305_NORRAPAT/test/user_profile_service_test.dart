import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_tracker/models/user_profile.dart';
import 'package:study_tracker/services/user_profile_service.dart';

// ignore: must_be_immutable
class _ThrowingFirestore extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      throw Exception('Firestore unavailable');
}

void main() {
  late FakeFirebaseFirestore fakeFs;
  late UserProfileService service;

  UserProfile makeProfile({
    String uid = 'uid1',
    String displayName = 'Alice',
    String studentId = '12345678901',
    String gender = 'Female',
    String grade = 'Year 1',
    String email = 'alice@test.com',
  }) =>
      UserProfile(
        uid: uid,
        displayName: displayName,
        studentId: studentId,
        gender: gender,
        grade: grade,
        email: email,
      );

  setUp(() {
    fakeFs = FakeFirebaseFirestore();
    service = UserProfileService(firestore: fakeFs);
  });

  // ── saveProfile ────────────────────────────────────────────────────────────
  group('saveProfile', () {
    test('creates document in users collection', () async {
      await service.saveProfile(makeProfile());
      final doc = await fakeFs.collection('users').doc('uid1').get();
      expect(doc.exists, true);
      expect(doc['displayName'], 'Alice');
      expect(doc['studentId'], '12345678901');
      expect(doc['gender'], 'Female');
      expect(doc['grade'], 'Year 1');
      expect(doc['email'], 'alice@test.com');
    });

    test('merge update does not overwrite unrelated fields', () async {
      await service.saveProfile(makeProfile());
      await service.saveProfile(makeProfile(displayName: 'Alice Updated'));
      final doc = await fakeFs.collection('users').doc('uid1').get();
      expect(doc['displayName'], 'Alice Updated');
      expect(doc['studentId'], '12345678901');
    });
  });

  // ── getProfile ─────────────────────────────────────────────────────────────
  group('getProfile', () {
    test('returns correct profile by uid', () async {
      await service.saveProfile(makeProfile());
      final fetched = await service.getProfile('uid1');
      expect(fetched, isNotNull);
      expect(fetched!.displayName, 'Alice');
      expect(fetched.studentId, '12345678901');
      expect(fetched.gender, 'Female');
      expect(fetched.grade, 'Year 1');
      expect(fetched.email, 'alice@test.com');
    });

    test('returns null for non-existent uid', () async {
      expect(await service.getProfile('nobody'), isNull);
    });
  });

  // ── profileStream ──────────────────────────────────────────────────────────
  group('profileStream', () {
    test('emits null when document does not exist', () async {
      expect(await service.profileStream('uid1').first, isNull);
    });

    test('emits profile after save', () async {
      await service.saveProfile(makeProfile());
      final result = await service.profileStream('uid1').first;
      expect(result, isNotNull);
      expect(result!.displayName, 'Alice');
    });

    test('reflects updated displayName after second save', () async {
      await service.saveProfile(makeProfile());
      await service.saveProfile(makeProfile(displayName: 'Bob'));
      final result = await service.profileStream('uid1').first;
      expect(result!.displayName, 'Bob');
    });
  });

  // ── error handling ─────────────────────────────────────────────────────────
  group('error handling', () {
    test('saveProfile wraps Firestore error as Exception', () async {
      final s = UserProfileService(firestore: _ThrowingFirestore());
      await expectLater(
        s.saveProfile(makeProfile()),
        throwsA(isA<Exception>().having(
            (e) => e.toString(), 'message', contains('Failed to save profile'))),
      );
    });

    test('getProfile wraps Firestore error as Exception', () async {
      final s = UserProfileService(firestore: _ThrowingFirestore());
      await expectLater(
        s.getProfile('uid1'),
        throwsA(isA<Exception>().having(
            (e) => e.toString(), 'message', contains('Failed to fetch profile'))),
      );
    });
  });

  // ── UserProfile model ──────────────────────────────────────────────────────
  group('UserProfile model', () {
    test('copyWith overrides only specified fields', () {
      final p = makeProfile();
      final updated = p.copyWith(displayName: 'Bob', grade: 'Year 2');
      expect(updated.displayName, 'Bob');
      expect(updated.grade, 'Year 2');
      expect(updated.studentId, p.studentId);
      expect(updated.gender, p.gender);
      expect(updated.email, p.email);
      expect(updated.uid, p.uid);
    });

    test('equality is based on uid only', () {
      final a = makeProfile(uid: 'u1', displayName: 'Alice');
      final b = makeProfile(uid: 'u1', displayName: 'Bob');
      expect(a, equals(b));
    });

    test('different uid means not equal', () {
      expect(makeProfile(uid: 'u1'), isNot(equals(makeProfile(uid: 'u2'))));
    });

    test('hashCode is consistent with equality', () {
      final a = makeProfile(uid: 'u1');
      final b = makeProfile(uid: 'u1');
      expect(a.hashCode, b.hashCode);
    });

    test('toFirestore excludes uid', () {
      final map = makeProfile().toFirestore();
      expect(map.containsKey('uid'), false);
      expect(map['displayName'], 'Alice');
      expect(map['studentId'], '12345678901');
    });

    test('copyWith with no arguments preserves all fields', () {
      final p = makeProfile();
      final copy = p.copyWith();
      expect(copy.uid, p.uid);
      expect(copy.displayName, p.displayName);
      expect(copy.studentId, p.studentId);
      expect(copy.gender, p.gender);
      expect(copy.grade, p.grade);
      expect(copy.email, p.email);
    });
  });
}
