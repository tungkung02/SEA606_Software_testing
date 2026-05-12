import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_tracker/main.dart';
import 'package:study_tracker/models/user_profile.dart';
import 'package:study_tracker/services/auth_service.dart';
import 'package:study_tracker/services/session_service.dart';
import 'package:study_tracker/services/user_profile_service.dart';
import 'package:study_tracker/utils/app_theme.dart';

// Wraps AuthGate in a minimal MaterialApp. No named routes needed because
// AuthGate renders LoginScreen / HomeScreen directly (not via navigation).
Widget _wrap(Widget child) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
    );

AuthService _signedInAuth({String uid = 'uid1'}) => AuthService(
      auth: MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: uid, displayName: 'Alice', email: 'alice@test.com'),
      ),
    );

AuthService _anonAuth() => AuthService(auth: MockFirebaseAuth());

// Simulates Firestore being unavailable during getProfile.
class _FailingProfileService extends UserProfileService {
  _FailingProfileService() : super(firestore: FakeFirebaseFirestore());

  // Do not call super — the base wraps its own try/catch; calling it would succeed silently.
  @override
  Future<UserProfile?> getProfile(String uid) async =>
      throw Exception('Firestore unavailable');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('AuthGate', () {
    testWidgets('shows LoginScreen when no user is signed in', (t) async {
      final fakeFs = FakeFirebaseFirestore();
      await t.pumpWidget(_wrap(AuthGate(
        authService: _anonAuth(),
        sessionService: SessionService(firestore: fakeFs),
        userProfileService: UserProfileService(firestore: fakeFs),
      )));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('login_button')), findsOneWidget);
    });

    testWidgets('shows OnboardingScreen when signed in but onboarding not done',
        (t) async {
      // Default mock values have no onboarding_done key → getOnboardingDone() returns false.
      final fakeFs = FakeFirebaseFirestore();
      await t.pumpWidget(_wrap(AuthGate(
        authService: _signedInAuth(),
        sessionService: SessionService(firestore: fakeFs),
        userProfileService: UserProfileService(firestore: fakeFs),
      )));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('get_started_button')), findsOneWidget);
      expect(find.byKey(const Key('add_session_button')), findsNothing);
    });

    testWidgets('writes profile fields to local storage after sign-in', (t) async {
      SharedPreferences.setMockInitialValues({'onboarding_done': true});
      final fakeFs = FakeFirebaseFirestore();
      await fakeFs.collection('users').doc('uid1').set({
        'displayName': 'Alice',
        'studentId': '12345678901',
        'gender': 'Female',
        'grade': 'Year 2',
        'email': 'alice@test.com',
      });

      await t.pumpWidget(_wrap(AuthGate(
        authService: _signedInAuth(),
        sessionService: SessionService(firestore: fakeFs),
        userProfileService: UserProfileService(firestore: fakeFs),
      )));
      await t.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('student_id'), '12345678901');
      expect(prefs.getString('gender'), 'Female');
      expect(prefs.getString('grade'), 'Year 2');
      expect(find.byKey(const Key('add_session_button')), findsOneWidget);
    });

    testWidgets('shows HomeScreen even when Firestore getProfile throws', (t) async {
      SharedPreferences.setMockInitialValues({'onboarding_done': true});
      final fakeFs = FakeFirebaseFirestore();
      await t.pumpWidget(_wrap(AuthGate(
        authService: _signedInAuth(),
        sessionService: SessionService(firestore: fakeFs),
        userProfileService: _FailingProfileService(),
      )));
      await t.pumpAndSettle();
      // HomeScreen was rendered — LoginScreen is not present.
      expect(find.byKey(const Key('login_button')), findsNothing);
      expect(find.byKey(const Key('add_session_button')), findsOneWidget);
    });

    testWidgets('local storage stays empty when no profile doc exists', (t) async {
      SharedPreferences.setMockInitialValues({'onboarding_done': true});
      final fakeFs = FakeFirebaseFirestore(); // no 'users/uid1' document
      await t.pumpWidget(_wrap(AuthGate(
        authService: _signedInAuth(),
        sessionService: SessionService(firestore: fakeFs),
        userProfileService: UserProfileService(firestore: fakeFs),
      )));
      await t.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('student_id'), isNull);
      expect(prefs.getString('gender'), isNull);
      expect(prefs.getString('grade'), isNull);
      expect(find.byKey(const Key('add_session_button')), findsOneWidget);
    });

    testWidgets('writes displayName from FirebaseAuth to local storage on sign-in',
        (t) async {
      SharedPreferences.setMockInitialValues({'onboarding_done': true});
      final fakeFs = FakeFirebaseFirestore();

      await t.pumpWidget(_wrap(AuthGate(
        authService: _signedInAuth(),
        sessionService: SessionService(firestore: fakeFs),
        userProfileService: UserProfileService(firestore: fakeFs),
      )));
      await t.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('display_name'), 'Alice');
    });
  });
}
