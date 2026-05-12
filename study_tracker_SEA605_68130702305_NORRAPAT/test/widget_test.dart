import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_tracker/models/study_session.dart';
import 'package:study_tracker/models/shared_resource.dart';
import 'package:study_tracker/screens/login_screen.dart';
import 'package:study_tracker/screens/register_screen.dart';
import 'package:study_tracker/screens/add_edit_session_screen.dart';
import 'package:study_tracker/screens/session_detail_screen.dart';
import 'package:study_tracker/screens/sessions_screen.dart';
import 'package:study_tracker/screens/shared_resources_screen.dart';
import 'package:study_tracker/screens/profile_screen.dart';
import 'package:study_tracker/screens/feedback_screen.dart';
import 'package:study_tracker/services/auth_service.dart';
import 'package:study_tracker/services/session_service.dart';
import 'package:study_tracker/services/shared_resource_service.dart';
import 'package:study_tracker/services/feedback_service.dart';
import 'package:study_tracker/utils/app_theme.dart';

// ── helpers ──────────────────────────────────────────────────────────────────

Widget _wrap(Widget child, {Map<String, WidgetBuilder>? routes}) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
      routes: routes ?? {},
    );

AuthService _signedInAuth({String uid = 'uid1', String displayName = 'Alice', String email = 'alice@test.com'}) =>
    AuthService(
        auth: MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(uid: uid, displayName: displayName, email: email)));

AuthService _anonAuth() => AuthService(auth: MockFirebaseAuth());

StudySession _makeSession({
  String id = 's1',
  String userId = 'uid1',
  String subject = 'Physics',
  int durationMinutes = 60,
  bool isCompleted = false,
}) =>
    StudySession(
      id: id,
      userId: userId,
      subject: subject,
      durationMinutes: durationMinutes,
      date: DateTime(2024, 6, 1, 10, 0),
      notes: 'Chapter 4',
      createdAt: DateTime(2024, 6, 1, 10, 0),
      isCompleted: isCompleted,
    );

SharedResource _makeResource({
  String id = 'r1',
  String authorId = 'uid1',
  String authorName = 'Alice',
  String title = 'Pomodoro Tip',
  String subject = 'Productivity',
  String content = '25-min focus blocks.',
}) =>
    SharedResource(
      id: id,
      authorId: authorId,
      authorName: authorName,
      title: title,
      subject: subject,
      content: content,
      createdAt: DateTime(2024, 5, 1),
    );

void main() {
// ── LoginScreen ───────────────────────────────────────────────────────────────
group('LoginScreen – widget', () {
  testWidgets('renders email, password, login button and register link',
      (t) async {
    await t.pumpWidget(_wrap(LoginScreen(authService: _anonAuth())));
    expect(find.byKey(const Key('email_field')), findsOneWidget);
    expect(find.byKey(const Key('password_field')), findsOneWidget);
    expect(find.byKey(const Key('login_button')), findsOneWidget);
    expect(find.byKey(const Key('register_link')), findsOneWidget);
  });

  testWidgets('shows app title', (t) async {
    await t.pumpWidget(_wrap(LoginScreen(authService: _anonAuth())));
    expect(find.text('Study Tracker'), findsOneWidget);
  });

  testWidgets('password is obscured by default', (t) async {
    await t.pumpWidget(_wrap(LoginScreen(authService: _anonAuth())));
    final field = t.widget<TextField>(find.descendant(
        of: find.byKey(const Key('password_field')),
        matching: find.byType(TextField)));
    expect(field.obscureText, true);
  });

  testWidgets('empty email shows validation error', (t) async {
    await t.pumpWidget(_wrap(LoginScreen(authService: _anonAuth())));
    await t.tap(find.byKey(const Key('login_button')));
    await t.pump();
    expect(find.text('Please enter your email'), findsOneWidget);
  });

  testWidgets('invalid email format shows error', (t) async {
    await t.pumpWidget(_wrap(LoginScreen(authService: _anonAuth())));
    await t.enterText(find.byKey(const Key('email_field')), 'notanemail');
    await t.tap(find.byKey(const Key('login_button')));
    await t.pump();
    expect(find.text('Please enter a valid email'), findsOneWidget);
  });

  testWidgets('empty password shows validation error', (t) async {
    await t.pumpWidget(_wrap(LoginScreen(authService: _anonAuth())));
    await t.enterText(find.byKey(const Key('email_field')), 'test@test.com');
    await t.tap(find.byKey(const Key('login_button')));
    await t.pump();
    expect(find.text('Please enter your password'), findsOneWidget);
  });

  testWidgets('short password shows minimum-length error', (t) async {
    await t.pumpWidget(_wrap(LoginScreen(authService: _anonAuth())));
    await t.enterText(find.byKey(const Key('email_field')), 'test@test.com');
    await t.enterText(find.byKey(const Key('password_field')), '123');
    await t.tap(find.byKey(const Key('login_button')));
    await t.pump();
    expect(find.text('Password must be at least 6 characters'), findsOneWidget);
  });

  testWidgets('password visibility toggle shows and hides text', (t) async {
    await t.pumpWidget(_wrap(LoginScreen(authService: _anonAuth())));
    TextField pw() => t.widget<TextField>(find.descendant(
        of: find.byKey(const Key('password_field')),
        matching: find.byType(TextField)));
    expect(pw().obscureText, true);
    await t.tap(find.byIcon(Icons.visibility_outlined));
    await t.pump();
    expect(pw().obscureText, false);
    await t.tap(find.byIcon(Icons.visibility_off_outlined));
    await t.pump();
    expect(pw().obscureText, true);
  });

  testWidgets('register link navigates to register screen', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: LoginScreen(authService: _anonAuth()),
      routes: {'/register': (_) => const Scaffold(body: Text('Register Page'))},
    ));
    await t.tap(find.byKey(const Key('register_link')));
    await t.pumpAndSettle();
    expect(find.text('Register Page'), findsOneWidget);
  });

  testWidgets('no errors on first render before any interaction', (t) async {
    await t.pumpWidget(_wrap(LoginScreen(authService: _anonAuth())));
    expect(find.text('Please enter your email'), findsNothing);
    expect(find.text('Please enter your password'), findsNothing);
  });
});

// ── RegisterScreen ────────────────────────────────────────────────────────────
group('RegisterScreen – widget', () {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  AuthService mockRegisterAuth() => AuthService(
      auth: MockFirebaseAuth(mockUser: MockUser(uid: 'uid1', email: 'test@test.com')));

  Future<void> tapRegister(WidgetTester t) async {
    await t.ensureVisible(find.byKey(const Key('register_button')));
    await t.tap(find.byKey(const Key('register_button')));
    await t.pump();
  }

  testWidgets('renders all form fields', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    expect(find.byKey(const Key('name_field')), findsOneWidget);
    expect(find.byKey(const Key('student_id_field')), findsOneWidget);
    expect(find.byKey(const Key('gender_field')), findsOneWidget);
    expect(find.byKey(const Key('grade_field')), findsOneWidget);
    expect(find.byKey(const Key('email_field')), findsOneWidget);
    expect(find.byKey(const Key('password_field')), findsOneWidget);
    expect(find.byKey(const Key('confirm_password_field')), findsOneWidget);
    expect(find.byKey(const Key('register_button')), findsOneWidget);
  });

  testWidgets('shows "Create Account" title', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    expect(find.text('Create Account'), findsWidgets);
  });

  testWidgets('empty name shows validation error', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await tapRegister(t);
    expect(find.text('Please enter your name'), findsOneWidget);
  });

  testWidgets('name shorter than 2 characters shows error', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('name_field')), 'A');
    await tapRegister(t);
    expect(find.text('Name must be at least 2 characters'), findsOneWidget);
  });

  testWidgets('empty student ID shows validation error', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('name_field')), 'Alice');
    await tapRegister(t);
    expect(find.text('Please enter your student ID'), findsOneWidget);
  });

  testWidgets('student ID not exactly 11 digits shows error', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('name_field')), 'Alice');
    await t.enterText(find.byKey(const Key('student_id_field')), '12345');
    await tapRegister(t);
    expect(find.text('Student ID must be exactly 11 digits'), findsOneWidget);
  });

  testWidgets('non-numeric student ID shows error', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('name_field')), 'Alice');
    await t.enterText(find.byKey(const Key('student_id_field')), 'ABCDEFGHIJK');
    await tapRegister(t);
    expect(find.text('Student ID must be exactly 11 digits'), findsOneWidget);
  });

  testWidgets('empty email shows validation error', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('name_field')), 'Alice');
    await t.enterText(find.byKey(const Key('student_id_field')), '12345678901');
    await t.enterText(find.byKey(const Key('grade_field')), 'Year 1');
    await tapRegister(t);
    expect(find.text('Please enter your email'), findsOneWidget);
  });

  testWidgets('invalid email format shows error', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('name_field')), 'Alice');
    await t.enterText(find.byKey(const Key('student_id_field')), '12345678901');
    await t.enterText(find.byKey(const Key('grade_field')), 'Year 1');
    await t.enterText(find.byKey(const Key('email_field')), 'bademail');
    await tapRegister(t);
    expect(find.text('Please enter a valid email'), findsOneWidget);
  });

  testWidgets('short password shows minimum-length error', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('name_field')), 'Alice');
    await t.enterText(find.byKey(const Key('student_id_field')), '12345678901');
    await t.enterText(find.byKey(const Key('grade_field')), 'Year 1');
    await t.enterText(find.byKey(const Key('email_field')), 'alice@test.com');
    await t.enterText(find.byKey(const Key('password_field')), '123');
    await t.enterText(find.byKey(const Key('confirm_password_field')), '123');
    await tapRegister(t);
    expect(find.text('Password must be at least 6 characters'), findsOneWidget);
  });

  testWidgets('mismatched passwords show error', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('name_field')), 'Alice');
    await t.enterText(find.byKey(const Key('student_id_field')), '12345678901');
    await t.enterText(find.byKey(const Key('grade_field')), 'Year 1');
    await t.enterText(find.byKey(const Key('email_field')), 'alice@test.com');
    await t.enterText(find.byKey(const Key('password_field')), 'password123');
    await t.enterText(find.byKey(const Key('confirm_password_field')), 'different456');
    await tapRegister(t);
    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  testWidgets('empty confirm password shows error', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('name_field')), 'Alice');
    await t.enterText(find.byKey(const Key('student_id_field')), '12345678901');
    await t.enterText(find.byKey(const Key('grade_field')), 'Year 1');
    await t.enterText(find.byKey(const Key('email_field')), 'alice@test.com');
    await t.enterText(find.byKey(const Key('password_field')), 'password123');
    await tapRegister(t);
    expect(find.text('Please confirm your password'), findsOneWidget);
  });

  // password strength indicator
  testWidgets('strength indicator is hidden before any password is typed', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    expect(find.text('Weak'), findsNothing);
    expect(find.text('Fair'), findsNothing);
    expect(find.text('Strong'), findsNothing);
    expect(find.text('Very Strong'), findsNothing);
  });

  testWidgets('strength indicator shows Weak for a password under 6 characters', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('password_field')), 'abc');
    await t.pump();
    expect(find.text('Weak'), findsOneWidget);
  });

  testWidgets('strength indicator shows Weak for a 6-char all-lowercase password', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('password_field')), 'abcdef');
    await t.pump();
    expect(find.text('Weak'), findsOneWidget);
  });

  testWidgets('strength indicator shows Fair for uppercase + lowercase + digit under 8 chars', (t) async {
    // score: uppercase(+1) + lowercase(+1) + digit(+1) = 3 → Fair
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('password_field')), 'Abcdef1');
    await t.pump();
    expect(find.text('Fair'), findsOneWidget);
  });

  testWidgets('strength indicator shows Strong for uppercase + lowercase + digit at 8+ chars', (t) async {
    // score: length>=8(+1) + uppercase(+1) + lowercase(+1) + digit(+1) = 4 → Strong
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('password_field')), 'Abcdef12');
    await t.pump();
    expect(find.text('Strong'), findsOneWidget);
  });

  testWidgets('strength indicator shows Very Strong for full character mix at 8+ chars', (t) async {
    // score: length>=8(+1) + uppercase(+1) + lowercase(+1) + digit(+1) + special(+1) = 5 → Very Strong
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('password_field')), 'Abcdef12!');
    await t.pump();
    expect(find.text('Very Strong'), findsOneWidget);
  });

  testWidgets('strength indicator upgrades as password becomes stronger', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));

    await t.enterText(find.byKey(const Key('password_field')), 'abc');
    await t.pump();
    expect(find.text('Weak'), findsOneWidget);

    await t.enterText(find.byKey(const Key('password_field')), 'Abcdef1');
    await t.pump();
    expect(find.text('Fair'), findsOneWidget);
    expect(find.text('Weak'), findsNothing);

    await t.enterText(find.byKey(const Key('password_field')), 'Abcdef12!');
    await t.pump();
    expect(find.text('Very Strong'), findsOneWidget);
    expect(find.text('Fair'), findsNothing);
  });

  testWidgets('strength indicator disappears when password field is cleared', (t) async {
    await t.pumpWidget(_wrap(RegisterScreen(authService: mockRegisterAuth())));
    await t.enterText(find.byKey(const Key('password_field')), 'Abcdef12!');
    await t.pump();
    expect(find.text('Very Strong'), findsOneWidget);

    await t.enterText(find.byKey(const Key('password_field')), '');
    await t.pump();
    expect(find.text('Weak'), findsNothing);
    expect(find.text('Fair'), findsNothing);
    expect(find.text('Strong'), findsNothing);
    expect(find.text('Very Strong'), findsNothing);
  });
});

// ── AddEditSessionScreen ──────────────────────────────────────────────────────
group('AddEditSessionScreen – widget', () {
  testWidgets('renders subject, notes and save button in add mode', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(AddEditSessionScreen(
      authService: _signedInAuth(),
      sessionService: SessionService(firestore: fakeFs),
    )));
    expect(find.byKey(const Key('subject_field')), findsOneWidget);
    expect(find.byKey(const Key('notes_field')), findsOneWidget);
    expect(find.byKey(const Key('save_button')), findsOneWidget);
  });

  testWidgets('shows "Log Session" as title in add mode', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(AddEditSessionScreen(
      authService: _signedInAuth(),
      sessionService: SessionService(firestore: fakeFs),
    )));
    expect(find.text('Log Session'), findsWidgets);
  });

  testWidgets('shows "Edit Session" as title in edit mode', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(AddEditSessionScreen(
      session: _makeSession(),
      authService: _signedInAuth(),
      sessionService: SessionService(firestore: fakeFs),
    )));
    expect(find.text('Edit Session'), findsOneWidget);
  });

  testWidgets('pre-fills subject field in edit mode', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(AddEditSessionScreen(
      session: _makeSession(subject: 'Chemistry'),
      authService: _signedInAuth(),
      sessionService: SessionService(firestore: fakeFs),
    )));
    expect(find.text('Chemistry'), findsOneWidget);
  });

  testWidgets('empty subject shows validation error on save', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(AddEditSessionScreen(
      authService: _signedInAuth(),
      sessionService: SessionService(firestore: fakeFs),
    )));
    await t.tap(find.byKey(const Key('save_button')));
    await t.pump();
    expect(find.text('Please enter a subject'), findsOneWidget);
  });
});

// ── SessionDetailScreen ───────────────────────────────────────────────────────
group('SessionDetailScreen – widget', () {
  testWidgets('renders session subject and detail info', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(SessionDetailScreen(
      session: _makeSession(),
      sessionService: SessionService(firestore: fakeFs),
    )));
    expect(find.text('Physics'), findsWidgets);
    expect(find.byKey(const Key('edit_button')), findsOneWidget);
    expect(find.byKey(const Key('delete_button')), findsOneWidget);
  });

  testWidgets('shows "Session Detail" app bar title', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(SessionDetailScreen(
      session: _makeSession(),
      sessionService: SessionService(firestore: fakeFs),
    )));
    expect(find.text('Session Detail'), findsOneWidget);
  });

  testWidgets('shows session notes', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(SessionDetailScreen(
      session: _makeSession(),
      sessionService: SessionService(firestore: fakeFs),
    )));
    expect(find.text('Chapter 4'), findsOneWidget);
  });

  testWidgets('tapping delete shows confirmation dialog', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(SessionDetailScreen(
      session: _makeSession(),
      sessionService: SessionService(firestore: fakeFs),
    )));
    await t.tap(find.byKey(const Key('delete_button')));
    await t.pumpAndSettle();
    expect(find.text('Delete Session'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('cancel on delete dialog closes without deletion', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(SessionDetailScreen(
      session: _makeSession(),
      sessionService: SessionService(firestore: fakeFs),
    )));
    await t.tap(find.byKey(const Key('delete_button')));
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(find.text('Session Detail'), findsOneWidget);
  });
});

// ── SessionsScreen ────────────────────────────────────────────────────────────
group('SessionsScreen – widget', () {
  testWidgets('renders "My Sessions" title and add button', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(SessionsScreen(
      authService: _signedInAuth(),
      sessionService: SessionService(firestore: fakeFs),
    )));
    await t.pump();
    expect(find.text('My Sessions'), findsOneWidget);
    expect(find.byKey(const Key('add_session_icon')), findsOneWidget);
  });

  testWidgets('shows sessions from Firestore', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    final service = SessionService(firestore: fakeFs);
    await service.createSession(_makeSession(subject: 'Biology'));
    await t.pumpWidget(_wrap(SessionsScreen(
      authService: _signedInAuth(),
      sessionService: service,
    )));
    await t.pumpAndSettle();
    expect(find.text('Biology'), findsWidgets);
  });

  testWidgets('shows empty state when user has no sessions', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(SessionsScreen(
      authService: _signedInAuth(),
      sessionService: SessionService(firestore: fakeFs),
    )));
    await t.pumpAndSettle();
    expect(find.text('Biology'), findsNothing);
  });
});

// ── SharedResourcesScreen ─────────────────────────────────────────────────────
group('SharedResourcesScreen – widget', () {
  testWidgets('renders "Community Resources" title and add button', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(SharedResourcesScreen(
      authService: _signedInAuth(),
      sharedResourceService: SharedResourceService(firestore: fakeFs),
    )));
    await t.pump();
    expect(find.text('Community Resources'), findsOneWidget);
    expect(find.byKey(const Key('add_resource_button')), findsOneWidget);
  });

  testWidgets('shows resources from Firestore', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    final service = SharedResourceService(firestore: fakeFs);
    await service.createResource(_makeResource(title: 'Exam Tips'));
    await t.pumpWidget(_wrap(SharedResourcesScreen(
      authService: _signedInAuth(),
      sharedResourceService: service,
    )));
    await t.pumpAndSettle();
    expect(find.text('Exam Tips'), findsOneWidget);
  });
});

// ── ProfileScreen ─────────────────────────────────────────────────────────────
group('ProfileScreen – widget', () {
  setUp(() => SharedPreferences.setMockInitialValues({
        'display_name': 'Alice',
        'student_id': '12345678901',
        'gender': 'Female',
        'grade': 'Year 2',
        'daily_goal_minutes': 90,
      }));

  testWidgets('renders edit profile, daily goal, feedback and sign out tiles',
      (t) async {
    await t.pumpWidget(_wrap(ProfileScreen(authService: _signedInAuth())));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('edit_profile_button')), findsOneWidget);
    expect(find.byKey(const Key('daily_goal_tile')), findsOneWidget);
    expect(find.byKey(const Key('feedback_tile')), findsOneWidget);
    expect(find.byKey(const Key('sign_out_tile')), findsOneWidget);
  });

  testWidgets('displays user name from auth', (t) async {
    await t.pumpWidget(_wrap(ProfileScreen(authService: _signedInAuth())));
    await t.pumpAndSettle();
    expect(find.text('Alice'), findsWidgets);
  });

  testWidgets('displays user email from auth', (t) async {
    await t.pumpWidget(
        _wrap(ProfileScreen(authService: _signedInAuth())));
    await t.pumpAndSettle();
    // Email appears in both the header and the detail row.
    expect(find.text('alice@test.com'), findsWidgets);
  });
});

// ── FeedbackScreen ────────────────────────────────────────────────────────────
group('FeedbackScreen – widget', () {
  testWidgets('renders type field, message field and submit button', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(FeedbackScreen(
      authService: _signedInAuth(),
      feedbackService: FeedbackService(firestore: fakeFs),
    )));
    expect(find.byKey(const Key('feedback_type_field')), findsOneWidget);
    expect(find.byKey(const Key('feedback_message_field')), findsOneWidget);
    expect(find.byKey(const Key('submit_feedback_button')), findsOneWidget);
  });

  testWidgets('shows "Send Feedback" title', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(FeedbackScreen(
      authService: _signedInAuth(),
      feedbackService: FeedbackService(firestore: fakeFs),
    )));
    expect(find.text('Send Feedback'), findsOneWidget);
  });

  testWidgets('empty message shows validation error on submit', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(FeedbackScreen(
      authService: _signedInAuth(),
      feedbackService: FeedbackService(firestore: fakeFs),
    )));
    await t.tap(find.byKey(const Key('submit_feedback_button')));
    await t.pump();
    expect(find.text('Please enter your message'), findsOneWidget);
  });

  testWidgets('type dropdown defaults to "General Comment"', (t) async {
    final fakeFs = FakeFirebaseFirestore();
    await t.pumpWidget(_wrap(FeedbackScreen(
      authService: _signedInAuth(),
      feedbackService: FeedbackService(firestore: fakeFs),
    )));
    expect(find.text('General Comment'), findsOneWidget);
  });
});

}
