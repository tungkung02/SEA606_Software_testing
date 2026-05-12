import 'dart:async';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'utils/app_theme.dart';
import 'utils/app_routes.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/home_screen.dart';
import 'screens/sessions_screen.dart';
import 'screens/add_edit_session_screen.dart';
import 'screens/session_detail_screen.dart';
import 'screens/shared_resources_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/feedback_screen.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/onboarding_screen.dart';
import 'models/study_session.dart';
import 'services/auth_service.dart';
import 'services/local_storage_service.dart';
import 'services/session_service.dart';
import 'services/shared_resource_service.dart';
import 'services/user_profile_service.dart';

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    final originalOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      log('Flutter Error: ${details.exception}');
      if (originalOnError != null) {
        originalOnError(details);
      } else {
        FlutterError.presentError(details);
      }
    };

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform);
      }
      runApp(const StudyTrackerApp());
    } catch (e) {
      log('Firebase initialization error: $e');
      runApp(_FirebaseErrorApp(message: e.toString()));
    }
  }, (error, stack) {
    log('Uncaught asynchronous error: $error');
  });
}

/// Constrains content width on web using a proportional formula:
/// maxWidth = clamp(screenWidth × 0.65, 480, 720).
/// Below 480 px the content fills the screen with no boxing.
class ResponsiveWrapper extends StatelessWidget {
  final bool isWeb;
  final Widget child;

  const ResponsiveWrapper({super.key, required this.isWeb, required this.child});

  static const _bgColor = Color(0xFFEEF0F3);
  static const _lower = 480.0;
  static const _upper = 720.0;

  @override
  Widget build(BuildContext context) {
    if (!isWeb) return child;

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final maxWidth = (screenWidth * 0.65).clamp(_lower, _upper);

        if (maxWidth >= screenWidth) return child;

        return ColoredBox(
          color: _bgColor,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Shown when Firebase.initializeApp() fails (wrong config, no network, etc.).
/// Gives the user a clear message and a retry button instead of silently
/// running on fake data.
class _FirebaseErrorApp extends StatelessWidget {
  final String message;
  const _FirebaseErrorApp({required this.message});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.cloud_off_outlined,
                    size: 56, color: AppTheme.error),
                const SizedBox(height: 20),
                const Text(
                  'Could not connect to Firebase',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Check your internet connection and make sure '
                  'Firebase is correctly configured, then restart the app.',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(color: AppTheme.textSecondary, fontSize: 14),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.error.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: AppTheme.error.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    message,
                    style: const TextStyle(
                        color: AppTheme.error, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class StudyTrackerApp extends StatelessWidget {
  final AuthService? authService;
  final SessionService? sessionService;
  final SharedResourceService? sharedResourceService;

  const StudyTrackerApp({
    super.key,
    this.authService,
    this.sessionService,
    this.sharedResourceService,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Study Tracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: AppRoutes.login,
      routes: {
        AppRoutes.login: (_) => AuthGate(
              authService: authService,
              sessionService: sessionService,
            ),
        AppRoutes.register: (_) =>
            RegisterScreen(authService: authService),
        AppRoutes.onboarding: (_) => const OnboardingScreen(),
        AppRoutes.home: (_) => HomeScreen(
              authService: authService,
              sessionService: sessionService,
            ),
        AppRoutes.sessions: (_) => SessionsScreen(
              authService: authService,
              sessionService: sessionService,
            ),
        AppRoutes.addSession: (_) => AddEditSessionScreen(
              sessionService: sessionService,
              authService: authService,
            ),
        AppRoutes.sharedResources: (_) => SharedResourcesScreen(
              authService: authService,
              sharedResourceService: sharedResourceService,
            ),
        AppRoutes.profile: (_) => ProfileScreen(authService: authService),
        AppRoutes.feedback: (_) => FeedbackScreen(authService: authService),
        AppRoutes.forgotPassword: (_) =>
            ForgotPasswordScreen(authService: authService),
      },
      onGenerateRoute: (settings) {
        if (settings.name == AppRoutes.sessionDetail) {
          final session = settings.arguments as StudySession;
          return MaterialPageRoute(
            builder: (_) => SessionDetailScreen(
              session: session,
              sessionService: sessionService,
            ),
          );
        }
        if (settings.name == AppRoutes.addSession) {
          final session = settings.arguments as StudySession?;
          return MaterialPageRoute(
            builder: (_) => AddEditSessionScreen(
              session: session,
              sessionService: sessionService,
              authService: authService,
            ),
          );
        }
        return null;
      },
    );
  }
}

/// Redirects to HomeScreen when a user is signed in, otherwise shows Login.
/// On sign-in, fetches the Firestore profile and writes it to local storage
/// before showing HomeScreen.
class AuthGate extends StatefulWidget {
  final AuthService? authService;
  final SessionService? sessionService;
  final UserProfileService? userProfileService;

  const AuthGate({
    super.key,
    this.authService,
    this.sessionService,
    this.userProfileService,
  });

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final AuthService _auth = widget.authService ?? AuthService();
  late final UserProfileService _profileService =
      widget.userProfileService ?? UserProfileService();

  String? _syncedUid;
  Future<bool>? _syncFuture;

  Future<bool> _syncProfile(String uid) async {
    final storage = await LocalStorageService.create();
    final displayName = _auth.currentUser?.displayName ?? '';
    if (displayName.isNotEmpty) {
      await storage.setDisplayName(displayName);
    }
    try {
      final profile = await _profileService.getProfile(uid);
      if (profile != null) {
        await Future.wait([
          if (profile.studentId.isNotEmpty) storage.setStudentId(profile.studentId),
          if (profile.gender.isNotEmpty)    storage.setGender(profile.gender),
          if (profile.grade.isNotEmpty)     storage.setGrade(profile.grade),
        ]);
      }
    } catch (e, st) {
      // Firestore unavailable — local cache remains active.
      log('Profile sync failed: $e', stackTrace: st);
    }
    return storage.getOnboardingDone();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _auth.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasData && snapshot.data != null) {
          final uid = snapshot.data!.uid;
          if (_syncedUid != uid) {
            _syncedUid = uid;
            _syncFuture = _syncProfile(uid);
          }
          return FutureBuilder<bool>(
            future: _syncFuture,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              if (snap.data != true) {
                return const OnboardingScreen();
              }
              return HomeScreen(
                authService: widget.authService,
                sessionService: widget.sessionService,
              );
            },
          );
        }
        return LoginScreen(authService: widget.authService);
      },
    );
  }
}
