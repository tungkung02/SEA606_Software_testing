import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/study_session.dart';

class SessionService {
  final FirebaseFirestore _firestore;
  static const String _col = 'study_sessions';

  SessionService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference get _ref => _firestore.collection(_col);

  // CREATE
  Future<StudySession> createSession(StudySession session) async {
    try {
      final doc = await _ref.add(session.toFirestore());
      return session.copyWith(id: doc.id);
    } catch (e) {
      throw Exception('Failed to create session: $e');
    }
  }

  // READ stream
  Stream<List<StudySession>> getSessionsStream(String userId) {
    return _ref
        .where('userId', isEqualTo: userId)
        .orderBy('date', descending: true)
        .snapshots()
        .map((s) => s.docs.map(StudySession.fromFirestore).toList());
  }

  // READ single
  Future<StudySession?> getSession(String id) async {
    try {
      final doc = await _ref.doc(id).get();
      if (!doc.exists) return null;
      return StudySession.fromFirestore(doc);
    } catch (e) {
      throw Exception('Failed to fetch session: $e');
    }
  }

  // UPDATE
  Future<void> updateSession(StudySession session) async {
    try {
      await _ref.doc(session.id).update(session.toFirestore());
    } catch (e) {
      throw Exception('Failed to update session: $e');
    }
  }

  // DELETE
  Future<void> deleteSession(String id) async {
    try {
      await _ref.doc(id).delete();
    } catch (e) {
      throw Exception('Failed to delete session: $e');
    }
  }

  // Today's sessions stream
  Stream<List<StudySession>> getTodaySessionsStream(String userId) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));
    return _ref
        .where('userId', isEqualTo: userId)
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('date', isLessThan: Timestamp.fromDate(end))
        .snapshots()
        .map((s) => s.docs.map(StudySession.fromFirestore).toList());
  }

  // Calculates consecutive-day streak ending today (or yesterday if today has
  // no completed sessions). Only completed sessions count toward the streak.
  static int calcStreak(List<StudySession> completedSessions) {
    if (completedSessions.isEmpty) return 0;

    final days = <DateTime>{};
    for (final s in completedSessions) {
      days.add(DateTime(s.date.year, s.date.month, s.date.day));
    }

    final now = DateTime.now();
    var day = DateTime(now.year, now.month, now.day);
    int streak = 0;

    if (!days.contains(day)) {
      day = day.subtract(const Duration(days: 1));
    }

    while (days.contains(day)) {
      streak++;
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }

  // Total minutes for user
  Future<int> getTotalMinutes(String userId) async {
    try {
      final snap = await _ref.where('userId', isEqualTo: userId).get();
      return snap.docs.fold<int>(
        0,
        (total, doc) =>
            total +
            ((doc.data() as Map<String, dynamic>)['durationMinutes'] as int? ??
                0),
      );
    } catch (_) {
      return 0;
    }
  }
}
