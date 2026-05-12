import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:study_tracker/services/auth_service.dart';

// ── test doubles ──────────────────────────────────────────────────────────────

/// A MockUser whose updateDisplayName throws a FirebaseAuthException.
// ignore: must_be_immutable
class _AuthExceptionUser extends MockUser {
  _AuthExceptionUser() : super(uid: 'uid', email: 'test@test.com');

  @override
  Future<void> updateDisplayName(String? value) {
    throw FirebaseAuthException(code: 'invalid-email');
  }
}

/// A MockUser whose updateDisplayName throws a plain Exception.
// ignore: must_be_immutable
class _GenericExceptionUser extends MockUser {
  _GenericExceptionUser() : super(uid: 'uid', email: 'test@test.com');

  @override
  Future<void> updateDisplayName(String? value) {
    throw Exception('network failure');
  }
}

// ── helpers ───────────────────────────────────────────────────────────────────

const _errEmail = 'err@test.com';
const _errPass = 'pass';

/// Returns a MockFirebaseAuth that throws [e] when signInWithEmailAndPassword
/// is called with [_errEmail] / [_errPass].
MockFirebaseAuth _signInThrows(Exception e) {
  final mock = MockFirebaseAuth();
  whenCalling(
    Invocation.method(
        #signInWithEmailAndPassword, null, {#email: _errEmail, #password: _errPass}),
  ).on(mock).thenThrow(e);
  return mock;
}

/// Returns a MockFirebaseAuth that throws [e] when createUserWithEmailAndPassword
/// is called with [_errEmail] / [_errPass].
MockFirebaseAuth _registerThrows(Exception e) {
  final mock = MockFirebaseAuth();
  whenCalling(
    Invocation.method(
        #createUserWithEmailAndPassword, null, {#email: _errEmail, #password: _errPass}),
  ).on(mock).thenThrow(e);
  return mock;
}

/// Shorthand for building a FirebaseAuthException with a given code.
FirebaseAuthException _fae(String code, {String? message}) =>
    FirebaseAuthException(code: code, message: message);

// ── tests ─────────────────────────────────────────────────────────────────────

void main() {
  // ── currentUser ────────────────────────────────────────────────────────────
  group('currentUser', () {
    test('is null when not signed in', () {
      final service = AuthService(auth: MockFirebaseAuth());
      expect(service.currentUser, isNull);
    });

    test('is set when signed in', () {
      final mockUser = MockUser(uid: 'uid1', email: 'test@test.com');
      final service =
          AuthService(auth: MockFirebaseAuth(mockUser: mockUser, signedIn: true));
      expect(service.currentUser, isNotNull);
      expect(service.currentUser!.email, 'test@test.com');
    });
  });

  // ── authStateChanges ───────────────────────────────────────────────────────
  group('authStateChanges', () {
    test('emits null when no user is signed in', () async {
      final service = AuthService(auth: MockFirebaseAuth());
      expect(await service.authStateChanges.first, isNull);
    });

    test('emits user when already signed in', () async {
      final mockUser = MockUser(uid: 'uid1', email: 'alice@test.com');
      final service =
          AuthService(auth: MockFirebaseAuth(mockUser: mockUser, signedIn: true));
      final user = await service.authStateChanges.first;
      expect(user?.email, 'alice@test.com');
    });
  });

  // ── signInWithEmail ────────────────────────────────────────────────────────
  group('signInWithEmail', () {
    test('returns credential with the mock user', () async {
      final mockUser = MockUser(uid: 'uid1', email: 'test@test.com');
      final service = AuthService(auth: MockFirebaseAuth(mockUser: mockUser));
      final cred = await service.signInWithEmail(
          email: 'test@test.com', password: 'password123');
      expect(cred.user, isNotNull);
      expect(cred.user!.uid, 'uid1');
    });

    test('trims whitespace from email before signing in', () async {
      final mockUser = MockUser(uid: 'uid1', email: 'test@test.com');
      final service = AuthService(auth: MockFirebaseAuth(mockUser: mockUser));
      final cred = await service.signInWithEmail(
          email: '  test@test.com  ', password: 'password123');
      expect(cred.user, isNotNull);
    });

    test('currentUser is populated after sign in', () async {
      final mockUser = MockUser(uid: 'uid1', email: 'test@test.com');
      final service = AuthService(auth: MockFirebaseAuth(mockUser: mockUser));
      await service.signInWithEmail(
          email: 'test@test.com', password: 'password123');
      expect(service.currentUser, isNotNull);
    });

    test('wraps FirebaseAuthException as Exception', () async {
      final service =
          AuthService(auth: _signInThrows(_fae('user-not-found')));
      await expectLater(
        service.signInWithEmail(email: _errEmail, password: _errPass),
        throwsA(isA<Exception>()),
      );
    });

    test('wraps generic exception as Exception with sign-in prefix', () async {
      final service =
          AuthService(auth: _signInThrows(Exception('network failure')));
      await expectLater(
        service.signInWithEmail(email: _errEmail, password: _errPass),
        throwsA(isA<Exception>().having(
            (e) => e.toString(), 'message', contains('Sign-in failed'))),
      );
    });
  });

  // ── registerWithEmail ──────────────────────────────────────────────────────
  group('registerWithEmail', () {
    test('returns a credential on success', () async {
      final mockUser = MockUser(uid: 'new_uid', email: 'new@test.com');
      final service = AuthService(auth: MockFirebaseAuth(mockUser: mockUser));
      final cred = await service.registerWithEmail(
        email: 'new@test.com',
        password: 'password123',
        displayName: 'Alice',
      );
      expect(cred.user, isNotNull);
    });

    test('trims whitespace from email', () async {
      final mockUser = MockUser(uid: 'uid2', email: 'new@test.com');
      final service = AuthService(auth: MockFirebaseAuth(mockUser: mockUser));
      final cred = await service.registerWithEmail(
        email: '  new@test.com  ',
        password: 'password123',
        displayName: 'Bob',
      );
      expect(cred.user, isNotNull);
    });

    test('wraps FirebaseAuthException as Exception', () async {
      final service =
          AuthService(auth: _registerThrows(_fae('email-already-in-use')));
      await expectLater(
        service.registerWithEmail(
            email: _errEmail, password: _errPass, displayName: 'X'),
        throwsA(isA<Exception>()),
      );
    });

    test('wraps generic exception as Exception with registration prefix',
        () async {
      final service =
          AuthService(auth: _registerThrows(Exception('disk full')));
      await expectLater(
        service.registerWithEmail(
            email: _errEmail, password: _errPass, displayName: 'X'),
        throwsA(isA<Exception>().having(
            (e) => e.toString(), 'message', contains('Registration failed'))),
      );
    });
  });

  // ── updateDisplayName ──────────────────────────────────────────────────────
  group('updateDisplayName', () {
    test('completes without throwing when user is signed in', () async {
      final mockUser = MockUser(uid: 'uid1', email: 'test@test.com');
      final service = AuthService(
          auth: MockFirebaseAuth(mockUser: mockUser, signedIn: true));
      expect(
        () => service.updateDisplayName('New Name'),
        returnsNormally,
      );
    });

    test('is a no-op and does not throw when no user is signed in', () async {
      final service = AuthService(auth: MockFirebaseAuth());
      await expectLater(service.updateDisplayName('Name'), completes);
    });

    test('wraps FirebaseAuthException from updateDisplayName as Exception',
        () async {
      final service = AuthService(
          auth: MockFirebaseAuth(
              mockUser: _AuthExceptionUser(), signedIn: true));
      await expectLater(
        service.updateDisplayName('New Name'),
        throwsA(isA<Exception>()),
      );
    });

    test('wraps generic exception from updateDisplayName as Exception',
        () async {
      final service = AuthService(
          auth: MockFirebaseAuth(
              mockUser: _GenericExceptionUser(), signedIn: true));
      await expectLater(
        service.updateDisplayName('New Name'),
        throwsA(isA<Exception>().having(
            (e) => e.toString(), 'message', contains('Failed to update name'))),
      );
    });
  });

  // ── signOut ────────────────────────────────────────────────────────────────
  group('signOut', () {
    test('clears currentUser after sign out', () async {
      final mockUser = MockUser(uid: 'uid1', email: 'test@test.com');
      final service = AuthService(
          auth: MockFirebaseAuth(mockUser: mockUser, signedIn: true));
      expect(service.currentUser, isNotNull);
      await service.signOut();
      expect(service.currentUser, isNull);
    });

    test('completes without throwing when not signed in', () async {
      final service = AuthService(auth: MockFirebaseAuth());
      await expectLater(service.signOut(), completes);
    });
  });

  // ── sendPasswordResetEmail ─────────────────────────────────────────────────
  group('sendPasswordResetEmail', () {
    test('completes without throwing on success', () async {
      final service = AuthService(auth: MockFirebaseAuth());
      await expectLater(
        service.sendPasswordResetEmail('test@test.com'),
        completes,
      );
    });

    test('trims whitespace from email before sending', () async {
      final mock = MockFirebaseAuth();
      whenCalling(
        Invocation.method(
            #sendPasswordResetEmail, null, {#email: '  test@test.com  '}),
      ).on(mock).thenThrow(FirebaseAuthException(code: 'invalid-email'));
      final service = AuthService(auth: mock);
      // If trim is missing the mock throws; if trim is applied the cleaned
      // email is not stubbed and the mock succeeds.
      await expectLater(
        service.sendPasswordResetEmail('  test@test.com  '),
        completes,
      );
    });

    test('wraps FirebaseAuthException as Exception', () async {
      final mock = MockFirebaseAuth();
      whenCalling(
        Invocation.method(
            #sendPasswordResetEmail, null, {#email: 'err@test.com'}),
      ).on(mock).thenThrow(FirebaseAuthException(code: 'network-request-failed'));
      final service = AuthService(auth: mock);
      await expectLater(
        service.sendPasswordResetEmail('err@test.com'),
        throwsA(isA<Exception>().having(
            (e) => e.toString(), 'message',
            contains('Network error'))),
      );
    });

    test('wraps generic exception as Exception with reset prefix', () async {
      final mock = MockFirebaseAuth();
      whenCalling(
        Invocation.method(
            #sendPasswordResetEmail, null, {#email: 'err@test.com'}),
      ).on(mock).thenThrow(Exception('disk full'));
      final service = AuthService(auth: mock);
      await expectLater(
        service.sendPasswordResetEmail('err@test.com'),
        throwsA(isA<Exception>().having(
            (e) => e.toString(), 'message',
            contains('Failed to send reset email'))),
      );
    });
  });

  // ── _mapAuthError — sign-in error codes ───────────────────────────────────
  group('_mapAuthError sign-in codes', () {
    Future<String> signInMessage(String code) async {
      final service = AuthService(auth: _signInThrows(_fae(code)));
      try {
        await service.signInWithEmail(email: _errEmail, password: _errPass);
      } catch (e) {
        return e.toString();
      }
      return '';
    }

    test('user-not-found', () async {
      expect(await signInMessage('user-not-found'),
          contains('No account found with this email'));
    });

    test('wrong-password', () async {
      expect(await signInMessage('wrong-password'),
          contains('Incorrect password'));
    });

    test('invalid-credential', () async {
      expect(await signInMessage('invalid-credential'),
          contains('Incorrect email or password'));
    });

    test('user-disabled', () async {
      expect(await signInMessage('user-disabled'),
          contains('account has been disabled'));
    });

    test('invalid-email', () async {
      expect(await signInMessage('invalid-email'),
          contains('valid email address'));
    });

    test('network-request-failed', () async {
      expect(await signInMessage('network-request-failed'),
          contains('Network error'));
    });

    test('too-many-requests', () async {
      expect(await signInMessage('too-many-requests'),
          contains('Too many attempts'));
    });

    test('operation-not-allowed', () async {
      expect(await signInMessage('operation-not-allowed'),
          contains('not enabled'));
    });

    test('channel-error', () async {
      expect(await signInMessage('channel-error'),
          contains('Could not reach Firebase'));
    });

    test('app-not-authorized', () async {
      expect(await signInMessage('app-not-authorized'),
          contains('not authorized'));
    });

    test('unknown code falls through to default with code appended', () async {
      expect(await signInMessage('some-unknown-code'),
          contains('code: some-unknown-code'));
    });
  });

  // ── _mapAuthError — registration error codes ──────────────────────────────
  group('_mapAuthError registration codes', () {
    Future<String> registerMessage(String code) async {
      final service = AuthService(auth: _registerThrows(_fae(code)));
      try {
        await service.registerWithEmail(
            email: _errEmail, password: _errPass, displayName: 'X');
      } catch (e) {
        return e.toString();
      }
      return '';
    }

    test('email-already-in-use', () async {
      expect(await registerMessage('email-already-in-use'),
          contains('already exists with this email'));
    });

    test('weak-password', () async {
      expect(await registerMessage('weak-password'),
          contains('at least 6 characters'));
    });
  });
}
