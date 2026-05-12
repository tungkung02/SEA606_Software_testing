import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/shared_resource.dart';

/// Handles the SHARED (public) data collection.
/// All authenticated users can READ all resources.
/// Users can CREATE, UPDATE, and DELETE only their own resources.
/// This satisfies R4: "Data must be shared among users based on defined access rules."
class SharedResourceService {
  final FirebaseFirestore _firestore;
  static const String _col = 'shared_resources';

  SharedResourceService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference get _ref => _firestore.collection(_col);

  // CREATE — any authenticated user can post a resource
  Future<SharedResource> createResource(SharedResource resource) async {
    try {
      final doc = await _ref.add(resource.toFirestore());
      return resource.copyWith(id: doc.id);
    } catch (e) {
      throw Exception('Failed to create resource: $e');
    }
  }

  // READ — stream of ALL resources (shared across all users)
  Stream<List<SharedResource>> getResourcesStream() {
    return _ref
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map(SharedResource.fromFirestore).toList());
  }

  // READ — single resource
  Future<SharedResource?> getResource(String id) async {
    try {
      final doc = await _ref.doc(id).get();
      if (!doc.exists) return null;
      return SharedResource.fromFirestore(doc);
    } catch (e) {
      throw Exception('Failed to fetch resource: $e');
    }
  }

  // UPDATE — only the author should update (enforced by Firestore rules)
  Future<void> updateResource(SharedResource resource) async {
    try {
      await _ref.doc(resource.id).update(resource.toFirestore());
    } catch (e) {
      throw Exception('Failed to update resource: $e');
    }
  }

  // DELETE — only the author should delete (enforced by Firestore rules)
  Future<void> deleteResource(String id) async {
    try {
      await _ref.doc(id).delete();
    } catch (e) {
      throw Exception('Failed to delete resource: $e');
    }
  }

  // READ — filter by subject
  Stream<List<SharedResource>> getResourcesBySubject(String subject) {
    return _ref
        .where('subject', isEqualTo: subject)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map(SharedResource.fromFirestore).toList());
  }
}
