import 'package:shared_preferences/shared_preferences.dart';

class LocalStorageService {
  static const String _keyDisplayName = 'display_name';
  static const String _keyStudentId = 'student_id';
  static const String _keyGender = 'gender';
  static const String _keyGrade = 'grade';
  static const String _keyLastSubjectFilter = 'last_subject_filter';
  static const String _keyDailyGoalMinutes = 'daily_goal_minutes';
  static const String _keyOnboardingDone = 'onboarding_done';
  static const String _keyPendingDisplayName = 'pending_display_name';

  final SharedPreferences _prefs;

  LocalStorageService(this._prefs);

  static Future<LocalStorageService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return LocalStorageService(prefs);
  }

  String? getDisplayName() => _prefs.getString(_keyDisplayName);
  Future<bool> setDisplayName(String name) =>
      _prefs.setString(_keyDisplayName, name);

  String? getStudentId() => _prefs.getString(_keyStudentId);
  Future<bool> setStudentId(String id) =>
      _prefs.setString(_keyStudentId, id);

  String? getGender() => _prefs.getString(_keyGender);
  Future<bool> setGender(String gender) =>
      _prefs.setString(_keyGender, gender);

  String? getGrade() => _prefs.getString(_keyGrade);
  Future<bool> setGrade(String grade) =>
      _prefs.setString(_keyGrade, grade);

  String getLastSubjectFilter() =>
      _prefs.getString(_keyLastSubjectFilter) ?? 'All';
  Future<bool> setLastSubjectFilter(String filter) =>
      _prefs.setString(_keyLastSubjectFilter, filter);

  int getDailyGoalMinutes() => _prefs.getInt(_keyDailyGoalMinutes) ?? 60;
  Future<bool> setDailyGoalMinutes(int minutes) =>
      _prefs.setInt(_keyDailyGoalMinutes, minutes);

  bool getOnboardingDone() => _prefs.getBool(_keyOnboardingDone) ?? false;
  Future<bool> setOnboardingDone(bool done) =>
      _prefs.setBool(_keyOnboardingDone, done);

  String getPendingDisplayName() =>
      _prefs.getString(_keyPendingDisplayName) ?? '';
  Future<bool> setPendingDisplayName(String name) =>
      _prefs.setString(_keyPendingDisplayName, name);
  Future<bool> clearPendingDisplayName() =>
      _prefs.remove(_keyPendingDisplayName);

  Future<bool> clearAll() => _prefs.clear();
}
