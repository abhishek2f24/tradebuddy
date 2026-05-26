import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import 'package:tradebuddy/data/models/trade_model.dart';
import 'package:tradebuddy/data/repositories/trade_repository.dart';
import 'package:tradebuddy/data/repositories/user_repository.dart';
import 'package:tradebuddy/features/auth/providers/auth_provider.dart';

class AddTradeState {
  final bool loading;
  final bool success;
  final String? error;

  const AddTradeState({
    this.loading = false,
    this.success = false,
    this.error,
  });

  AddTradeState copyWith({bool? loading, bool? success, String? error}) =>
      AddTradeState(
        loading: loading ?? this.loading,
        success: success ?? this.success,
        error: error,
      );
}

class AddTradeNotifier extends StateNotifier<AddTradeState> {
  final Ref _ref;

  AddTradeNotifier(this._ref) : super(const AddTradeState());

  Future<String?> _saveScreenshotLocally(File screenshot, String tradeId) async {
    final appDir = await getApplicationDocumentsDirectory();
    final screenshotsDir = Directory('${appDir.path}/screenshots');
    if (!screenshotsDir.existsSync()) {
      screenshotsDir.createSync(recursive: true);
    }
    final dest = File('${screenshotsDir.path}/$tradeId.jpg');
    await screenshot.copy(dest.path);
    return dest.path;
  }

  Future<void> submitTrade({
    required String symbol,
    required String tradeType,
    required double entryPrice,
    required double exitPrice,
    required double quantity,
    required DateTime entryTime,
    required DateTime exitTime,
    required int confidenceLevel,
    required bool followedPlan,
    required String rulingEmotion,
    required String mistakeType,
    String? notes,
    File? screenshot,
  }) async {
    state = state.copyWith(loading: true);
    try {
      final uid = _ref.read(currentUserProvider)!.uid;
      final tradeId = const Uuid().v4();

      String? screenshotPath;
      if (screenshot != null) {
        screenshotPath = await _saveScreenshotLocally(screenshot, tradeId);
      }

      final trade = TradeModel(
        id: tradeId,
        userId: uid,
        symbol: symbol.toUpperCase(),
        tradeType: tradeType,
        entryPrice: entryPrice,
        exitPrice: exitPrice,
        quantity: quantity,
        entryTime: entryTime,
        exitTime: exitTime,
        screenshotPath: screenshotPath,
        notes: notes?.trim().isEmpty ?? true ? null : notes?.trim(),
        confidenceLevel: confidenceLevel,
        followedPlan: followedPlan,
        rulingEmotion: rulingEmotion,
        mistakeType: mistakeType,
        createdAt: DateTime.now(),
      );

      await _ref.read(tradeRepositoryProvider).addTrade(trade);
      await _ref.read(userRepositoryProvider).incrementTradeCount();

      state = state.copyWith(loading: false, success: true);
    } catch (e) {
      state = state.copyWith(loading: false, error: e.toString());
    }
  }
}

final addTradeProvider =
    StateNotifierProvider.autoDispose<AddTradeNotifier, AddTradeState>((ref) {
  return AddTradeNotifier(ref);
});
