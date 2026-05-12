import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_tracker/services/local_storage_service.dart';

void main() {
  late LocalStorageService storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    storage = LocalStorageService(prefs);
  });

  // ── Daily Goal ─────────────────────────────────────────────────────────────
  group('Daily Goal', () {
    test('returns default 60 when not set', () =>
        expect(storage.getDailyGoalMinutes(), 60));

    test('persists set value', () async {
      await storage.setDailyGoalMinutes(90);
      expect(storage.getDailyGoalMinutes(), 90);
    });

    test('can be updated multiple times', () async {
      await storage.setDailyGoalMinutes(30);
      await storage.setDailyGoalMinutes(180);
      expect(storage.getDailyGoalMinutes(), 180);
    });
  });

  // ── Display Name ───────────────────────────────────────────────────────────
  group('Display Name', () {
    test('returns null when not set', () =>
        expect(storage.getDisplayName(), isNull));

    test('persists name', () async {
      await storage.setDisplayName('Alice');
      expect(storage.getDisplayName(), 'Alice');
    });
  });

  // ── Student ID ─────────────────────────────────────────────────────────────
  group('Student ID', () {
    test('returns null when not set', () =>
        expect(storage.getStudentId(), isNull));

    test('persists student ID', () async {
      await storage.setStudentId('12345678901');
      expect(storage.getStudentId(), '12345678901');
    });

    test('can be updated', () async {
      await storage.setStudentId('11111111111');
      await storage.setStudentId('22222222222');
      expect(storage.getStudentId(), '22222222222');
    });
  });

  // ── Gender ─────────────────────────────────────────────────────────────────
  group('Gender', () {
    test('returns null when not set', () =>
        expect(storage.getGender(), isNull));

    test('persists gender', () async {
      await storage.setGender('Female');
      expect(storage.getGender(), 'Female');
    });

    test('can be updated', () async {
      await storage.setGender('Male');
      await storage.setGender('Non-binary');
      expect(storage.getGender(), 'Non-binary');
    });
  });

  // ── Grade / Level ──────────────────────────────────────────────────────────
  group('Grade / Level', () {
    test('returns null when not set', () =>
        expect(storage.getGrade(), isNull));

    test('persists grade', () async {
      await storage.setGrade('Year 2');
      expect(storage.getGrade(), 'Year 2');
    });

    test('can be updated', () async {
      await storage.setGrade('Year 1');
      await storage.setGrade("Master's Year 2");
      expect(storage.getGrade(), "Master's Year 2");
    });
  });

  // ── Subject Filter ─────────────────────────────────────────────────────────
  group('Subject Filter', () {
    test('returns "All" when not set', () =>
        expect(storage.getLastSubjectFilter(), 'All'));

    test('persists filter value', () async {
      await storage.setLastSubjectFilter('Mathematics');
      expect(storage.getLastSubjectFilter(), 'Mathematics');
    });
  });

  // ── Onboarding ─────────────────────────────────────────────────────────────
  group('Onboarding', () {
    test('returns false when not set', () =>
        expect(storage.getOnboardingDone(), false));

    test('persists true', () async {
      await storage.setOnboardingDone(true);
      expect(storage.getOnboardingDone(), true);
    });
  });

  // ── Pending Display Name ───────────────────────────────────────────────────
  group('Pending Display Name', () {
    test('returns empty string when not set', () =>
        expect(storage.getPendingDisplayName(), ''));

    test('persists pending name', () async {
      await storage.setPendingDisplayName('Alice');
      expect(storage.getPendingDisplayName(), 'Alice');
    });

    test('clearPendingDisplayName removes the value', () async {
      await storage.setPendingDisplayName('Bob');
      await storage.clearPendingDisplayName();
      expect(storage.getPendingDisplayName(), '');
    });
  });

  // ── clearAll ───────────────────────────────────────────────────────────────
  group('clearAll', () {
    test('resets all values to their defaults', () async {
      await storage.setDailyGoalMinutes(120);
      await storage.setDisplayName('Test User');
      await storage.setStudentId('12345678901');
      await storage.setGender('Male');
      await storage.setGrade('Year 3');
      await storage.setLastSubjectFilter('Physics');
      await storage.setOnboardingDone(true);

      await storage.clearAll();

      // Re-create from cleared prefs to check defaults
      final prefs = await SharedPreferences.getInstance();
      final fresh = LocalStorageService(prefs);

      expect(fresh.getDailyGoalMinutes(), 60);
      expect(fresh.getDisplayName(), isNull);
      expect(fresh.getStudentId(), isNull);
      expect(fresh.getGender(), isNull);
      expect(fresh.getGrade(), isNull);
      expect(fresh.getLastSubjectFilter(), 'All');
      expect(fresh.getOnboardingDone(), false);
    });

    test('also clears pending_display_name', () async {
      await storage.setPendingDisplayName('Alice');
      await storage.clearAll();

      final prefs = await SharedPreferences.getInstance();
      final fresh = LocalStorageService(prefs);

      expect(fresh.getPendingDisplayName(), '');
    });
  });
}
