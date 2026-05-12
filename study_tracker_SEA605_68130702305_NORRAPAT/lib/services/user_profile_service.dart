import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_profile.dart';

class UserProfileService {
  final FirebaseFirestore _firestore;
  static const _col = 'users';

  UserProfileService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance; // coverage:ignore-line

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _firestore.collection(_col).doc(uid);

  Future<void> saveProfile(UserProfile profile) async {
    try {
      await _doc(profile.uid)
          .set(profile.toFirestore(), SetOptions(merge: true));
    } catch (e) {
      throw Exception('Failed to save profile: $e');
    }
  }

  Future<UserProfile?> getProfile(String uid) async {
    try {
      final snap = await _doc(uid).get();
      if (!snap.exists) return null;
      return UserProfile.fromFirestore(snap);
    } catch (e) {
      throw Exception('Failed to fetch profile: $e');
    }
  }

  Stream<UserProfile?> profileStream(String uid) {
    return _doc(uid).snapshots().map(
        (snap) => snap.exists ? UserProfile.fromFirestore(snap) : null);
  }
}
