import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradebuddy/core/constants/app_constants.dart';
import 'package:tradebuddy/data/models/user_model.dart';
import 'package:tradebuddy/features/auth/providers/auth_provider.dart';

final userRepositoryProvider = Provider<UserRepository>((ref) {
  final uid = ref.watch(currentUserProvider)?.uid ?? '';
  return UserRepository(uid: uid);
});

final currentUserModelProvider = StreamProvider<UserModel?>((ref) {
  final repo = ref.watch(userRepositoryProvider);
  return repo.watchUser();
});

class UserRepository {
  final String uid;
  final _db = FirebaseFirestore.instance;

  UserRepository({required this.uid});

  DocumentReference<Map<String, dynamic>> get _userDoc =>
      _db.collection(CollectionNames.users).doc(uid);

  Stream<UserModel?> watchUser() {
    return _userDoc.snapshots().map((doc) {
      if (!doc.exists) return null;
      return UserModel.fromFirestore(doc);
    });
  }

  Future<UserModel?> getUser() async {
    final doc = await _userDoc.get();
    if (!doc.exists) return null;
    return UserModel.fromFirestore(doc);
  }

  Future<void> createUser({required String email}) async {
    final now = DateTime.now();
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    await _userDoc.set({
      'email': email,
      'isPremium': false,
      'tradesThisMonth': 0,
      'currentMonthKey': monthKey,
      'currentStreak': 0,
      'longestStreak': 0,
      'createdAt': Timestamp.fromDate(now),
    });
  }

  Future<void> incrementTradeCount() async {
    final now = DateTime.now();
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final user = await getUser();

    if (user == null) return;

    // Reset count if new month
    final updates = <String, dynamic>{
      'lastTradeDate': Timestamp.fromDate(now),
    };

    if (user.currentMonthKey != monthKey) {
      updates['tradesThisMonth'] = 1;
      updates['currentMonthKey'] = monthKey;
    } else {
      updates['tradesThisMonth'] = FieldValue.increment(1);
    }

    // Streak logic
    final lastDate = user.lastTradeDate;
    if (lastDate == null) {
      updates['currentStreak'] = 1;
      updates['longestStreak'] = 1;
    } else {
      final dayDiff = now.difference(lastDate).inDays;
      if (dayDiff <= 1) {
        final newStreak = user.currentStreak + 1;
        updates['currentStreak'] = newStreak;
        if (newStreak > user.longestStreak) {
          updates['longestStreak'] = newStreak;
        }
      } else {
        updates['currentStreak'] = 1;
      }
    }

    await _userDoc.update(updates);
  }

  Future<void> setPremium({required DateTime expiresAt}) async {
    await _userDoc.update({
      'isPremium': true,
      'premiumExpiresAt': Timestamp.fromDate(expiresAt),
    });
  }
}
