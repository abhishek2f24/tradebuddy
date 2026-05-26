import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String id;
  final String email;
  final String? displayName;
  final bool isPremium;
  final DateTime? premiumExpiresAt;
  final int tradesThisMonth;
  final String currentMonthKey; // 'yyyy-MM'
  final int currentStreak;
  final int longestStreak;
  final DateTime? lastTradeDate;
  final DateTime createdAt;

  const UserModel({
    required this.id,
    required this.email,
    this.displayName,
    required this.isPremium,
    this.premiumExpiresAt,
    required this.tradesThisMonth,
    required this.currentMonthKey,
    required this.currentStreak,
    required this.longestStreak,
    this.lastTradeDate,
    required this.createdAt,
  });

  bool get canLogTrade => isPremium || tradesThisMonth < 20;

  Map<String, dynamic> toFirestore() => {
        'email': email,
        'displayName': displayName,
        'isPremium': isPremium,
        'premiumExpiresAt': premiumExpiresAt != null
            ? Timestamp.fromDate(premiumExpiresAt!)
            : null,
        'tradesThisMonth': tradesThisMonth,
        'currentMonthKey': currentMonthKey,
        'currentStreak': currentStreak,
        'longestStreak': longestStreak,
        'lastTradeDate': lastTradeDate != null
            ? Timestamp.fromDate(lastTradeDate!)
            : null,
        'createdAt': Timestamp.fromDate(createdAt),
      };

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return UserModel(
      id: doc.id,
      email: d['email'] as String,
      displayName: d['displayName'] as String?,
      isPremium: d['isPremium'] as bool? ?? false,
      premiumExpiresAt: d['premiumExpiresAt'] != null
          ? (d['premiumExpiresAt'] as Timestamp).toDate()
          : null,
      tradesThisMonth: d['tradesThisMonth'] as int? ?? 0,
      currentMonthKey: d['currentMonthKey'] as String? ?? '',
      currentStreak: d['currentStreak'] as int? ?? 0,
      longestStreak: d['longestStreak'] as int? ?? 0,
      lastTradeDate: d['lastTradeDate'] != null
          ? (d['lastTradeDate'] as Timestamp).toDate()
          : null,
      createdAt: (d['createdAt'] as Timestamp).toDate(),
    );
  }

  UserModel copyWith({
    bool? isPremium,
    DateTime? premiumExpiresAt,
    int? tradesThisMonth,
    String? currentMonthKey,
    int? currentStreak,
    int? longestStreak,
    DateTime? lastTradeDate,
  }) =>
      UserModel(
        id: id,
        email: email,
        displayName: displayName,
        isPremium: isPremium ?? this.isPremium,
        premiumExpiresAt: premiumExpiresAt ?? this.premiumExpiresAt,
        tradesThisMonth: tradesThisMonth ?? this.tradesThisMonth,
        currentMonthKey: currentMonthKey ?? this.currentMonthKey,
        currentStreak: currentStreak ?? this.currentStreak,
        longestStreak: longestStreak ?? this.longestStreak,
        lastTradeDate: lastTradeDate ?? this.lastTradeDate,
        createdAt: createdAt,
      );
}
