import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../api/api_error.dart';
import '../../features/subscription/data/subscription_repository.dart';

// Web-safe platform detection (no `dart:io`, which breaks `flutter build web`).
bool _isIOS() => defaultTargetPlatform == TargetPlatform.iOS;
bool _isMobile() =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;

/// Native store (Apple App Store / Google Play) in-app purchase of the vendor
/// subscription, for the mobile builds only.
///
/// Web/desktop keep the existing hosted checkout (`PaymentCheckoutScreen`);
/// every store call here is guarded by [isSupported] so those platforms never
/// touch the store plugin.
///
/// Flow: [buy] kicks off a non-consumable purchase; results arrive
/// asynchronously on [InAppPurchase.purchaseStream], which this service listens
/// to (start it with [start]). On `purchased`/`restored` it extracts the
/// platform verification token and POSTs it to the backend
/// (`SubscriptionRepository.verifyIap`) for server-side validation, then
/// finalises the transaction with `completePurchase`. Outcomes are surfaced
/// through the callbacks passed to [start].
///
/// This is a scaffold: it becomes end-to-end testable once the four store
/// products (`premium_monthly`, `premium_yearly`, `gold_monthly`,
/// `gold_yearly`) exist in App Store Connect / Play Console and the backend
/// `POST /subscriptions/iap/verify` endpoint is live.
class IapService {
  IapService({SubscriptionRepository? repository, InAppPurchase? iap})
      : _repo = repository ?? SubscriptionRepository(),
        _iap = iap ?? InAppPurchase.instance;

  final SubscriptionRepository _repo;
  final InAppPurchase _iap;

  StreamSubscription<List<PurchaseDetails>>? _sub;

  // Callbacks, wired by [start].
  void Function(Map<String, dynamic> result)? _onSuccess;
  void Function(String message)? _onError;
  VoidCallback? _onCanceled;
  VoidCallback? _onPending;

  /// tier + billing cycle → store product id.
  static const Map<String, String> productIds = {
    'PREMIUM|MONTHLY': 'premium_monthly',
    'PREMIUM|YEARLY': 'premium_yearly',
    'GOLD|MONTHLY': 'gold_monthly',
    'GOLD|YEARLY': 'gold_yearly',
  };

  static Set<String> get _allProductIds => productIds.values.toSet();

  /// The store's "manage subscriptions" page for the current platform, or null
  /// on web/desktop (which have no native store subscription to manage).
  static String? get manageSubscriptionsUrl {
    if (kIsWeb) return null;
    if (_isIOS()) return 'https://apps.apple.com/account/subscriptions';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'https://play.google.com/store/account/subscriptions';
    }
    return null;
  }

  /// The store product id for a [tier]/[cycle] pair, or null when there is no
  /// purchasable product (e.g. BASIC, which is free).
  static String? productIdFor(String tier, String cycle) =>
      productIds['${tier.toUpperCase()}|${cycle.toUpperCase()}'];

  /// True only on a mobile device where the store billing service is available.
  /// Web and desktop always return false.
  Future<bool> isSupported() async {
    if (kIsWeb) return false;
    if (!_isMobile()) return false;
    try {
      return await _iap.isAvailable();
    } catch (_) {
      return false;
    }
  }

  /// Begins listening to the purchase stream and records the outcome callbacks.
  /// Call once (e.g. from a screen's `initState`) before [buy]/[restorePurchases],
  /// and pair with [dispose]. No-op on unsupported platforms.
  void start({
    required void Function(Map<String, dynamic> result) onSuccess,
    required void Function(String message) onError,
    VoidCallback? onCanceled,
    VoidCallback? onPending,
  }) {
    _onSuccess = onSuccess;
    _onError = onError;
    _onCanceled = onCanceled;
    _onPending = onPending;

    if (kIsWeb || !_isMobile()) return;
    _sub ??= _iap.purchaseStream.listen(
      _onPurchasesUpdated,
      onError: (Object e) => _onError?.call(humanizeError(e)),
    );
  }

  /// Loads the store's [ProductDetails] for the four subscription products.
  /// Returns an empty list on unsupported platforms.
  Future<List<ProductDetails>> loadProducts() async {
    if (!await isSupported()) return const [];
    final response = await _iap.queryProductDetails(_allProductIds);
    return response.productDetails;
  }

  /// Starts a purchase for the product mapped to [tier]/[cycle]. Returns true
  /// when the purchase flow was launched; the actual result (verified success,
  /// error, cancel, pending) arrives via the callbacks passed to [start].
  ///
  /// Throws an [ApiException]-friendly message via [onError]-style surfacing is
  /// left to the stream; this method throws only if the product is unknown or
  /// unavailable so the caller can stop its progress UI.
  Future<bool> buy(String tier, String cycle) async {
    final productId = productIdFor(tier, cycle);
    if (productId == null) {
      throw const ApiException('This plan is not available for in-app purchase.');
    }
    if (!await isSupported()) {
      throw const ApiException('In-app purchases are not available on this device.');
    }
    final response = await _iap.queryProductDetails({productId});
    ProductDetails? product;
    for (final p in response.productDetails) {
      if (p.id == productId) {
        product = p;
        break;
      }
    }
    if (product == null) {
      throw const ApiException('This subscription is not available right now.');
    }
    return _iap.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: product),
    );
  }

  /// Asks the store to re-deliver the user's existing purchases; restored ones
  /// flow through the same verification path as new purchases.
  Future<void> restorePurchases() async {
    if (!await isSupported()) return;
    await _iap.restorePurchases();
  }

  Future<void> _onPurchasesUpdated(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          _onPending?.call();
          break;
        case PurchaseStatus.canceled:
          _onCanceled?.call();
          if (purchase.pendingCompletePurchase) {
            await _iap.completePurchase(purchase);
          }
          break;
        case PurchaseStatus.error:
          _onError?.call(humanizeError(purchase.error));
          if (purchase.pendingCompletePurchase) {
            await _iap.completePurchase(purchase);
          }
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verifyAndComplete(purchase);
          break;
      }
    }
  }

  Future<void> _verifyAndComplete(PurchaseDetails purchase) async {
    final platform = _isIOS() ? 'apple' : 'google';
    try {
      final result = await _repo.verifyIap(
        platform: platform,
        productId: purchase.productID,
        purchaseToken: purchase.verificationData.serverVerificationData,
      );
      _onSuccess?.call(result);
    } catch (e) {
      _onError?.call(humanizeError(e));
    } finally {
      if (purchase.pendingCompletePurchase) {
        await _iap.completePurchase(purchase);
      }
    }
  }

  /// Cancels the purchase-stream subscription. Call from the owner's `dispose`.
  void dispose() {
    _sub?.cancel();
    _sub = null;
    _onSuccess = null;
    _onError = null;
    _onCanceled = null;
    _onPending = null;
  }
}
