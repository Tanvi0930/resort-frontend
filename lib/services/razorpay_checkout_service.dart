import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'razorpay_web_bridge_stub.dart'
    if (dart.library.js_interop) 'razorpay_web_bridge_web.dart';

class RazorpaySuccessResult {
  final String orderId;
  final String paymentId;
  final String signature;

  const RazorpaySuccessResult({
    required this.orderId,
    required this.paymentId,
    required this.signature,
  });
}

class RazorpayCheckoutService {
  Razorpay? _razorpay;

  void openCheckout({
    required String keyId,
    required String orderId,
    required int amountPaise,
    required String currency,
    required String resortName,
    required String description,
    required String customerName,
    required String customerEmail,
    required String customerContact,
    required void Function(RazorpaySuccessResult result) onSuccess,
    required void Function(String message) onFailure,
  }) {
    final cleanName = customerName.trim();
    final cleanEmail = customerEmail.trim();
    final digitsOnly = customerContact.replaceAll(RegExp(r'[^0-9]'), '');

    final prefill = <String, dynamic>{};
    if (cleanName.isNotEmpty) {
      prefill['name'] = cleanName;
    }
    if (cleanEmail.contains('@') && cleanEmail.contains('.')) {
      prefill['email'] = cleanEmail;
    }
    if (digitsOnly.length >= 10 && digitsOnly.length <= 13) {
      prefill['contact'] = digitsOnly;
    }

    final options = <String, dynamic>{
      'key': keyId.trim(),
      'order_id': orderId.trim(),
      'amount': amountPaise,
      'currency': currency.trim().toUpperCase(),
      'name': 'Resort Hub',
      'description': description,
      if (prefill.isNotEmpty) 'prefill': prefill,
      'notes': {
        'resort': resortName,
      },
      'theme': {
        'color': '#0F9D94',
      },
    };

    if (kIsWeb) {
      openRazorpayWebCheckout(
        options: options,
        onSuccess: (oid, pid, sig) {
          onSuccess(RazorpaySuccessResult(
            orderId: oid.isNotEmpty ? oid : orderId,
            paymentId: pid,
            signature: sig,
          ));
        },
        onFailure: onFailure,
      );
      return;
    }

    final isMobile = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (!isMobile) {
      onFailure('Razorpay Checkout is supported on Android, iOS, and Web.');
      return;
    }

    dispose();
    final razorpay = Razorpay();
    _razorpay = razorpay;

    razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse response) {
      onSuccess(RazorpaySuccessResult(
        orderId: (response.orderId != null && response.orderId!.isNotEmpty)
            ? response.orderId!
            : orderId,
        paymentId: response.paymentId ?? '',
        signature: response.signature ?? '',
      ));
    });

    razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse response) {
      final msg = response.message ?? 'Payment failed (${response.code ?? 'error'}).';
      onFailure(msg);
    });

    razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse response) {
      onFailure('External wallet selected: ${response.walletName ?? 'wallet'}.');
    });

    try {
      razorpay.open(options);
    } catch (e) {
      onFailure('Unable to launch Razorpay Checkout: $e');
    }
  }

  void dispose() {
    _razorpay?.clear();
    _razorpay = null;
  }
}
