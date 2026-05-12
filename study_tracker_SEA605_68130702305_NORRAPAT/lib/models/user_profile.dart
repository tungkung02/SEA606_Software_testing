import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  final String uid;
  final String displayName;
  final String studentId;
  final String gender;
  final String grade;
  final String email;

  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.studentId,
    required this.gender,
    required this.grade,
    required this.email,
  });

  factory UserProfile.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return UserProfile(
      uid: doc.id,
      displayName: d['displayName'] as String? ?? '',
      studentId: d['studentId'] as String? ?? '',
      gender: d['gender'] as String? ?? '',
      grade: d['grade'] as String? ?? '',
      email: d['email'] as String? ?? '',
    );
  }

  Map<String, dynamic> toFirestore() => {
        'displayName': displayName,
        'studentId': studentId,
        'gender': gender,
        'grade': grade,
        'email': email,
      };

  UserProfile copyWith({
    String? displayName,
    String? studentId,
    String? gender,
    String? grade,
    String? email,
  }) =>
      UserProfile(
        uid: uid,
        displayName: displayName ?? this.displayName,
        studentId: studentId ?? this.studentId,
        gender: gender ?? this.gender,
        grade: grade ?? this.grade,
        email: email ?? this.email,
      );

  @override
  bool operator ==(Object other) =>
      other is UserProfile && other.uid == uid;

  @override
  int get hashCode => uid.hashCode;
}
