import 'package:cloud_firestore/cloud_firestore.dart';

class FeedbackService {
  final FirebaseFirestore _firestore;
  static const String _col = 'feedback';

  FeedbackService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance; // coverage:ignore-line

  Future<void> submitFeedback({
    required String userId,
    required String userEmail,
    required String type,
    required String message,
  }) async {
    try {
      await _firestore.collection(_col).add({
        'userId': userId,
        'userEmail': userEmail,
        'type': type,
        'message': message.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to submit feedback: $e');
    }
  }
}
