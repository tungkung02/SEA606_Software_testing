import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth;

  AuthService({FirebaseAuth? auth})
      : _auth = auth ?? FirebaseAuth.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
          email: email.trim(), password: password);
    } on FirebaseAuthException catch (e) {
      throw Exception(_mapAuthError(e));
    } catch (e) {
      throw Exception('Sign-in failed: $e');
    }
  }

  Future<UserCredential> registerWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
          email: email.trim(), password: password);

      // updateDisplayName is non-critical — account is already created.
      // A failure here must not roll back the registration.
      try {
        await cred.user?.updateDisplayName(displayName.trim());
      } catch (_) {
        // Display name can be set later from the profile screen.
      }

      return cred;
    } on FirebaseAuthException catch (e) {
      throw Exception(_mapAuthError(e));
    } catch (e) {
      throw Exception('Registration failed: $e');
    }
  }

  Future<void> updateDisplayName(String name) async {
    try {
      await _auth.currentUser?.updateDisplayName(name.trim());
    } on FirebaseAuthException catch (e) {
      throw Exception(_mapAuthError(e));
    } catch (e) {
      throw Exception('Failed to update name: $e');
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw Exception(_mapAuthError(e));
    } catch (e) {
      throw Exception('Failed to send reset email: $e');
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  /// Maps a [FirebaseAuthException] to a human-readable message.
  String _mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      // ── sign-in errors ──────────────────────────────────────────────────
      case 'user-not-found':
        return 'No account found with this email.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      // Newer Firebase SDK consolidates user-not-found + wrong-password.
      case 'invalid-credential':
        return 'Incorrect email or password. Please try again.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact support.';

      // ── registration errors ─────────────────────────────────────────────
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';

      // ── shared errors ───────────────────────────────────────────────────
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';

      // ── configuration / setup errors ────────────────────────────────────
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled. '
            'Enable it in the Firebase Console → Authentication → Sign-in methods.';
      case 'channel-error':
        return 'Could not reach Firebase. Check your connection and app configuration.';
      case 'app-not-authorized':
        return 'This app is not authorized to use Firebase Authentication.';

      default:
        // Include the raw code so it is easy to diagnose unexpected errors.
        final code = e.code;
        final msg = e.message ?? 'An error occurred. Please try again.';
        return '$msg (code: $code)';
    }
  }
}
