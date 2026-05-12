import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_tracker/screens/onboarding_screen.dart';
import 'package:study_tracker/utils/app_routes.dart';
import 'package:study_tracker/utils/app_theme.dart';

Widget _wrap({Map<String, WidgetBuilder>? routes}) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: const OnboardingScreen(),
      routes: routes ?? {},
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // ── rendering ──────────────────────────────────────────────────────────────
  group('OnboardingScreen – rendering', () {
    testWidgets('shows welcome heading', (t) async {
      await t.pumpWidget(_wrap());
      expect(find.textContaining('Welcome to Study Tracker'), findsOneWidget);
    });

    testWidgets('shows all six goal chips', (t) async {
      await t.pumpWidget(_wrap());
      for (final mins in [30, 60, 90, 120, 180, 240]) {
        expect(find.byKey(Key('goal_chip_$mins')), findsOneWidget);
      }
    });

    testWidgets('60-minute chip is selected by default', (t) async {
      await t.pumpWidget(_wrap());
      final chip = t.widget<ChoiceChip>(find.byKey(const Key('goal_chip_60')));
      expect(chip.selected, true);
    });

    testWidgets('shows Get Started button', (t) async {
      await t.pumpWidget(_wrap());
      expect(find.byKey(const Key('get_started_button')), findsOneWidget);
    });
  });

  // ── goal selection ─────────────────────────────────────────────────────────
  group('OnboardingScreen – goal selection', () {
    testWidgets('tapping a chip selects it and deselects previous', (t) async {
      await t.pumpWidget(_wrap());

      await t.tap(find.byKey(const Key('goal_chip_90')));
      await t.pump();

      final chip90 = t.widget<ChoiceChip>(find.byKey(const Key('goal_chip_90')));
      final chip60 = t.widget<ChoiceChip>(find.byKey(const Key('goal_chip_60')));
      expect(chip90.selected, true);
      expect(chip60.selected, false);
    });
  });

  // ── Get Started ────────────────────────────────────────────────────────────
  group('OnboardingScreen – Get Started', () {
    testWidgets('tapping Get Started navigates to home', (t) async {
      await t.pumpWidget(_wrap(routes: {
        AppRoutes.home: (_) => const Scaffold(body: Text('HomePage')),
      }));

      await t.tap(find.byKey(const Key('get_started_button')));
      await t.pumpAndSettle();

      expect(find.text('HomePage'), findsOneWidget);
    });

    testWidgets('saves onboarding_done = true to local storage', (t) async {
      await t.pumpWidget(_wrap(routes: {
        AppRoutes.home: (_) => const Scaffold(body: Text('HomePage')),
      }));

      await t.tap(find.byKey(const Key('get_started_button')));
      await t.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('onboarding_done'), true);
    });

    testWidgets('saves the selected daily goal to local storage', (t) async {
      await t.pumpWidget(_wrap(routes: {
        AppRoutes.home: (_) => const Scaffold(body: Text('HomePage')),
      }));

      await t.tap(find.byKey(const Key('goal_chip_90')));
      await t.pump();
      await t.tap(find.byKey(const Key('get_started_button')));
      await t.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('daily_goal_minutes'), 90);
    });

    testWidgets('default goal of 60 minutes is saved when no chip is changed',
        (t) async {
      await t.pumpWidget(_wrap(routes: {
        AppRoutes.home: (_) => const Scaffold(body: Text('HomePage')),
      }));

      await t.tap(find.byKey(const Key('get_started_button')));
      await t.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('daily_goal_minutes'), 60);
    });
  });
}
