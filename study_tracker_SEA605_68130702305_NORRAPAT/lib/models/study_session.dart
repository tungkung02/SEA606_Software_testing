import 'package:cloud_firestore/cloud_firestore.dart';

class StudySession {
  final String id;
  final String userId;
  final String subject;
  final int durationMinutes;
  final DateTime date;
  final String notes;
  final bool isCompleted;
  final DateTime createdAt;

  StudySession({
    required this.id,
    required this.userId,
    required this.subject,
    required this.durationMinutes,
    required this.date,
    this.notes = '',
    this.isCompleted = false,
    required this.createdAt,
  });

  factory StudySession.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return StudySession(
      id: doc.id,
      userId: data['userId'] ?? '',
      subject: data['subject'] ?? '',
      durationMinutes: data['durationMinutes'] ?? 0,
      date: (data['date'] as Timestamp).toDate(),
      notes: data['notes'] ?? '',
      isCompleted: data['isCompleted'] ?? false,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'userId': userId,
        'subject': subject,
        'durationMinutes': durationMinutes,
        'date': Timestamp.fromDate(date),
        'notes': notes,
        'isCompleted': isCompleted,
        'createdAt': Timestamp.fromDate(createdAt),
      };

  StudySession copyWith({
    String? id,
    String? userId,
    String? subject,
    int? durationMinutes,
    DateTime? date,
    String? notes,
    bool? isCompleted,
    DateTime? createdAt,
  }) =>
      StudySession(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        subject: subject ?? this.subject,
        durationMinutes: durationMinutes ?? this.durationMinutes,
        date: date ?? this.date,
        notes: notes ?? this.notes,
        isCompleted: isCompleted ?? this.isCompleted,
        createdAt: createdAt ?? this.createdAt,
      );

  String get formattedDuration {
    final h = durationMinutes ~/ 60;
    final m = durationMinutes % 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StudySession && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
