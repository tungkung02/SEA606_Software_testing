import 'package:cloud_firestore/cloud_firestore.dart';

class SharedResource {
  final String id;
  final String authorId;
  final String authorName;
  final String title;
  final String content;
  final String subject;
  final DateTime createdAt;

  SharedResource({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.title,
    required this.content,
    required this.subject,
    required this.createdAt,
  });

  factory SharedResource.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return SharedResource(
      id: doc.id,
      authorId: data['authorId'] ?? '',
      authorName: data['authorName'] ?? 'Anonymous',
      title: data['title'] ?? '',
      content: data['content'] ?? '',
      subject: data['subject'] ?? '',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'authorId': authorId,
        'authorName': authorName,
        'title': title,
        'content': content,
        'subject': subject,
        'createdAt': Timestamp.fromDate(createdAt),
      };

  SharedResource copyWith({
    String? id,
    String? authorId,
    String? authorName,
    String? title,
    String? content,
    String? subject,
    DateTime? createdAt,
  }) =>
      SharedResource(
        id: id ?? this.id,
        authorId: authorId ?? this.authorId,
        authorName: authorName ?? this.authorName,
        title: title ?? this.title,
        content: content ?? this.content,
        subject: subject ?? this.subject,
        createdAt: createdAt ?? this.createdAt,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SharedResource && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
