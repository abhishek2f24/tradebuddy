import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradebuddy/core/constants/app_constants.dart';
import 'package:tradebuddy/data/models/trade_model.dart';
import 'package:tradebuddy/features/auth/providers/auth_provider.dart';

final tradeRepositoryProvider = Provider<TradeRepository>((ref) {
  final uid = ref.watch(currentUserProvider)?.uid ?? '';
  return TradeRepository(uid: uid);
});

class TradeRepository {
  final String uid;
  final _db = FirebaseFirestore.instance;

  TradeRepository({required this.uid});

  CollectionReference<Map<String, dynamic>> get _trades =>
      _db.collection(CollectionNames.trades);

  Future<void> addTrade(TradeModel trade) async {
    await _trades.doc(trade.id).set(trade.toFirestore());
  }

  Future<void> deleteTrade(String id) async {
    await _trades.doc(id).delete();
  }

  Future<TradeModel?> getTrade(String id) async {
    final doc = await _trades.doc(id).get();
    if (!doc.exists) return null;
    return TradeModel.fromFirestore(doc);
  }

  Stream<List<TradeModel>> watchUserTrades() {
    return _trades
        .where('userId', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map(TradeModel.fromFirestore).toList());
  }

  Stream<List<TradeModel>> watchTodayTrades() {
    final startOfDay = DateTime.now().copyWith(hour: 0, minute: 0, second: 0, millisecond: 0);
    return _trades
        .where('userId', isEqualTo: uid)
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map(TradeModel.fromFirestore).toList());
  }

  Future<int> countTradesThisMonth(String monthKey) async {
    final snap = await _trades
        .where('userId', isEqualTo: uid)
        .where('createdAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(DateTime.parse('$monthKey-01')))
        .count()
        .get();
    return snap.count ?? 0;
  }
}
