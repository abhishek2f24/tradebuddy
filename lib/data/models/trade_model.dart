import 'package:cloud_firestore/cloud_firestore.dart';

class TradeModel {
  final String id;
  final String userId;

  // Trade basics
  final String symbol;
  final String tradeType;
  final double entryPrice;
  final double exitPrice;
  final double quantity;
  final DateTime entryTime;
  final DateTime exitTime;
  // Local file path — no cloud storage needed
  final String? screenshotPath;
  final String? notes;

  // Emotional tracking
  final int confidenceLevel;
  final bool followedPlan;
  final String rulingEmotion;
  final String mistakeType;

  // Computed
  final double pnl;
  final bool isWin;

  final DateTime createdAt;

  TradeModel({
    required this.id,
    required this.userId,
    required this.symbol,
    required this.tradeType,
    required this.entryPrice,
    required this.exitPrice,
    required this.quantity,
    required this.entryTime,
    required this.exitTime,
    this.screenshotPath,
    this.notes,
    required this.confidenceLevel,
    required this.followedPlan,
    required this.rulingEmotion,
    required this.mistakeType,
    required this.createdAt,
  })  : pnl = (exitPrice - entryPrice) * quantity,
        isWin = (exitPrice - entryPrice) * quantity > 0;

  Map<String, dynamic> toFirestore() => {
        'userId': userId,
        'symbol': symbol,
        'tradeType': tradeType,
        'entryPrice': entryPrice,
        'exitPrice': exitPrice,
        'quantity': quantity,
        'entryTime': Timestamp.fromDate(entryTime),
        'exitTime': Timestamp.fromDate(exitTime),
        'screenshotPath': screenshotPath,
        'notes': notes,
        'confidenceLevel': confidenceLevel,
        'followedPlan': followedPlan,
        'rulingEmotion': rulingEmotion,
        'mistakeType': mistakeType,
        'pnl': pnl,
        'isWin': isWin,
        'createdAt': Timestamp.fromDate(createdAt),
      };

  factory TradeModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return TradeModel(
      id: doc.id,
      userId: d['userId'] as String,
      symbol: d['symbol'] as String,
      tradeType: d['tradeType'] as String,
      entryPrice: (d['entryPrice'] as num).toDouble(),
      exitPrice: (d['exitPrice'] as num).toDouble(),
      quantity: (d['quantity'] as num).toDouble(),
      entryTime: (d['entryTime'] as Timestamp).toDate(),
      exitTime: (d['exitTime'] as Timestamp).toDate(),
      screenshotPath: d['screenshotPath'] as String?,
      notes: d['notes'] as String?,
      confidenceLevel: d['confidenceLevel'] as int,
      followedPlan: d['followedPlan'] as bool,
      rulingEmotion: d['rulingEmotion'] as String,
      mistakeType: d['mistakeType'] as String,
      createdAt: (d['createdAt'] as Timestamp).toDate(),
    );
  }

  Duration get tradeDuration => exitTime.difference(entryTime);
}
