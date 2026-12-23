import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// What the store returned for a successful purchase. RevenueCat has
/// checked it with Apple or Google before this is returned, so the order is
/// saved as Paid. The transaction id lets the team find it in RevenueCat.
class PaymentReceipt {
  const PaymentReceipt({
    required this.productId,
    required this.transactionId,
    required this.store,
  });

  final String productId;
  final String transactionId;

  /// `app_store` or `play_store`.
  final String store;
}

/// The person closed the Apple or Google payment sheet.
class PaymentCancelled implements Exception {
  const PaymentCancelled();
}

/// The payment did not go through; [message] is safe to show.
class PaymentFailed implements Exception {
  const PaymentFailed(this.message);

  final String message;

  @override
  String toString() => message;
}

/// In-app purchases for service packages (Apple and Google, via RevenueCat).
abstract interface class PaymentService {
  /// False when no RevenueCat key is set for this platform: orders are then
  /// placed without payment, as before.
  bool get enabled;

  /// The store's price for [productId] in the person's currency, e.g.
  /// "Rs 22,400" or "$80.00"; null if the store does not know it.
  Future<String?> priceFor(String productId);

  /// Opens the store's payment sheet for [productId] as user [userId].
  /// Throws [PaymentCancelled] or [PaymentFailed].
  Future<PaymentReceipt> buy(String productId, {required String userId});

  /// The service for this build: RevenueCat if its public key was given with
  /// --dart-define, otherwise payments off. Tests replace it.
  static PaymentService current = PaymentService.fromEnvironment();

  factory PaymentService.fromEnvironment() {
    const androidKey = String.fromEnvironment('REVENUECAT_ANDROID_KEY');
    const iosKey = String.fromEnvironment('REVENUECAT_IOS_KEY');
    if (kIsWeb) return const NoPayments();
    final key = Platform.isAndroid
        ? androidKey
        : (Platform.isIOS ? iosKey : '');
    return key.isEmpty ? const NoPayments() : RevenueCatPayments(key);
  }
}

/// Payments switched off (no key yet, tests, web).
class NoPayments implements PaymentService {
  const NoPayments();

  @override
  bool get enabled => false;

  @override
  Future<String?> priceFor(String productId) async => null;

  @override
  Future<PaymentReceipt> buy(String productId, {required String userId}) =>
      throw const PaymentFailed('Payments are not available yet.');
}

/// RevenueCat: one SDK for the App Store and Google Play.
class RevenueCatPayments implements PaymentService {
  RevenueCatPayments(this.apiKey);

  /// RevenueCat's public SDK key for this platform (not a secret).
  final String apiKey;

  bool _configured = false;
  String? _userId;

  @override
  bool get enabled => true;

  Future<void> _ready(String? userId) async {
    if (!_configured) {
      await Purchases.configure(
        PurchasesConfiguration(apiKey)..appUserID = userId,
      );
      _configured = true;
      _userId = userId;
    } else if (userId != null && userId != _userId) {
      // Purchases belong to the signed-in Firebase user.
      await Purchases.logIn(userId);
      _userId = userId;
    }
  }

  Future<StoreProduct?> _product(String productId) async {
    final products = await Purchases.getProducts([
      productId,
    ], productCategory: ProductCategory.nonSubscription);
    return products.isEmpty ? null : products.first;
  }

  @override
  Future<String?> priceFor(String productId) async {
    try {
      await _ready(null);
      return (await _product(productId))?.priceString;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<PaymentReceipt> buy(String productId, {required String userId}) async {
    try {
      await _ready(userId);
      final product = await _product(productId);
      if (product == null) {
        throw const PaymentFailed(
          'This package is not available for purchase yet.',
        );
      }
      final result = await Purchases.purchase(
        PurchaseParams.storeProduct(product),
      );
      return PaymentReceipt(
        productId: productId,
        transactionId: result.storeTransaction.transactionIdentifier,
        store: Platform.isIOS ? 'app_store' : 'play_store',
      );
    } on PlatformException catch (error) {
      final code = PurchasesErrorHelper.getErrorCode(error);
      if (code == PurchasesErrorCode.purchaseCancelledError) {
        throw const PaymentCancelled();
      }
      throw PaymentFailed(switch (code) {
        PurchasesErrorCode.networkError =>
          'Could not reach the store. Check your internet and try again.',
        PurchasesErrorCode.paymentPendingError =>
          'Your payment is still pending. Once it completes, open Get Help '
              'and the team will set up your order.',
        PurchasesErrorCode.productNotAvailableForPurchaseError =>
          'This package is not available for purchase yet.',
        PurchasesErrorCode.purchaseNotAllowedError =>
          'Purchases are not allowed on this device.',
        _ => 'The payment did not go through. Please try again.',
      });
    }
  }
}
