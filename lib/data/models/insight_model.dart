import 'package:cloud_firestore/cloud_firestore.dart';

enum InsightType { psychology, performance, pattern, warning }

class InsightModel {
  final String id;
  final String userId;
  final InsightType type;
  final String title;
  final String body;
  final String weekKey; // 'yyyy-Www'
  final DateTime generatedAt;

  const InsightModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    required this.body,
    required this.weekKey,
    required this.generatedAt,
  });

  Map<String, dynamic> toFirestore() => {
        'userId': userId,
        'type': type.name,
        'title': title,
        'body': body,
        'weekKey': weekKey,
        'generatedAt': Timestamp.fromDate(generatedAt),
      };

  factory InsightModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return InsightModel(
      id: doc.id,
      userId: d['userId'] as String,
      type: InsightType.values.firstWhere((e) => e.name == d['type']),
      title: d['title'] as String,
      body: d['body'] as String,
      weekKey: d['weekKey'] as String,
      generatedAt: (d['generatedAt'] as Timestamp).toDate(),
    );
  }
}
