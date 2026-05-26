import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:tradebuddy/core/constants/app_constants.dart';
import 'package:tradebuddy/data/repositories/user_repository.dart';

class PremiumState {
  final bool available;
  final bool loading;
  final List<ProductDetails> products;
  final String? error;
  final bool purchaseSuccess;

  const PremiumState({
    this.available = false,
    this.loading = true,
    this.products = const [],
    this.error,
    this.purchaseSuccess = false,
  });

  PremiumState copyWith({
    bool? available,
    bool? loading,
    List<ProductDetails>? products,
    String? error,
    bool? purchaseSuccess,
  }) =>
      PremiumState(
        available: available ?? this.available,
        loading: loading ?? this.loading,
        products: products ?? this.products,
        error: error,
        purchaseSuccess: purchaseSuccess ?? this.purchaseSuccess,
      );
}

class PremiumNotifier extends StateNotifier<PremiumState> {
  final Ref _ref;
  final _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  PremiumNotifier(this._ref) : super(const PremiumState()) {
    _init();
  }

  Future<void> _init() async {
    final available = await _iap.isAvailable();
    if (!available) {
      state = state.copyWith(available: false, loading: false);
      return;
    }

    _sub = _iap.purchaseStream.listen(_handlePurchaseUpdate);

    final response = await _iap.queryProductDetails({
      AppConstants.premiumMonthlyId,
      AppConstants.premiumYearlyId,
    });

    state = state.copyWith(
      available: true,
      loading: false,
      products: response.productDetails,
      error: response.error?.message,
    );
  }

  Future<void> _handlePurchaseUpdate(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        await _verifyAndGrant(purchase);
        await _iap.completePurchase(purchase);
      } else if (purchase.status == PurchaseStatus.error) {
        state = state.copyWith(error: purchase.error?.message ?? 'Purchase failed');
      }
    }
  }

  Future<void> _verifyAndGrant(PurchaseDetails purchase) async {
    // In production: verify receipt server-side before granting
    final isMonthly = purchase.productID == AppConstants.premiumMonthlyId;
    final expiresAt = DateTime.now().add(isMonthly
        ? const Duration(days: 32)
        : const Duration(days: 366));

    await _ref.read(userRepositoryProvider).setPremium(expiresAt: expiresAt);
    state = state.copyWith(purchaseSuccess: true);
  }

  Future<void> purchase(ProductDetails product) async {
    state = state.copyWith(loading: true);
    final param = PurchaseParam(productDetails: product);
    await _iap.buyNonConsumable(purchaseParam: param);
    state = state.copyWith(loading: false);
  }

  Future<void> restore() async {
    state = state.copyWith(loading: true);
    await _iap.restorePurchases();
    state = state.copyWith(loading: false);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final premiumProvider =
    StateNotifierProvider.autoDispose<PremiumNotifier, PremiumState>((ref) {
  return PremiumNotifier(ref);
});
