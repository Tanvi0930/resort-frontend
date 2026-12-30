import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

typedef RazorpayWebSuccessCallback = void Function(
  String orderId,
  String paymentId,
  String signature,
);
typedef RazorpayWebErrorCallback = void Function(String message);

@JS('Razorpay')
external JSFunction? get _razorpayConstructor;

@JS('document')
external JSObject get _document;

@JS()
extension type _RazorpayResponse(JSObject _) implements JSObject {
  @JS('razorpay_order_id')
  external JSString? get razorpayOrderId;
  @JS('razorpay_payment_id')
  external JSString? get razorpayPaymentId;
  @JS('razorpay_signature')
  external JSString? get razorpaySignature;
}

@JS()
extension type _RazorpayErrorResponse(JSObject _) implements JSObject {
  external JSObject? get error;
}

Future<bool> _ensureCheckoutScriptLoaded() async {
  if (_razorpayConstructor != null) return true;

  final completer = Completer<bool>();
  final script = _document.callMethod<JSObject>('createElement'.toJS, 'script'.toJS);
  script.setProperty('src'.toJS, 'https://checkout.razorpay.com/v1/checkout.js'.toJS);
  script.setProperty('async'.toJS, true.toJS);
  script.setProperty(
    'onload'.toJS,
    (() {
      if (!completer.isCompleted) {
        completer.complete(_razorpayConstructor != null);
      }
    }).toJS,
  );
  script.setProperty(
    'onerror'.toJS,
    (() {
      if (!completer.isCompleted) completer.complete(false);
    }).toJS,
  );

  final head = _document.getProperty<JSObject?>('head'.toJS) ??
      _document.getProperty<JSObject?>('body'.toJS);
  if (head == null) return false;
  head.callMethod('appendChild'.toJS, script);

  return completer.future.timeout(
    const Duration(seconds: 8),
    onTimeout: () => _razorpayConstructor != null,
  );
}

JSObject _mapToPlainJsObject(Map<String, dynamic> map) {
  final obj = JSObject();
  map.forEach((key, value) {
    if (value == null) return;
    if (value is String) {
      obj.setProperty(key.toJS, value.toJS);
    } else if (value is int) {
      obj.setProperty(key.toJS, value.toJS);
    } else if (value is double) {
      obj.setProperty(key.toJS, value.toJS);
    } else if (value is bool) {
      obj.setProperty(key.toJS, value.toJS);
    } else if (value is Map<String, dynamic>) {
      obj.setProperty(key.toJS, _mapToPlainJsObject(value));
    } else if (value is Map) {
      obj.setProperty(
        key.toJS,
        _mapToPlainJsObject(Map<String, dynamic>.from(value)),
      );
    } else {
      obj.setProperty(key.toJS, value.toString().toJS);
    }
  });
  return obj;
}

void openRazorpayWebCheckout({
  required Map<String, dynamic> options,
  required RazorpayWebSuccessCallback onSuccess,
  required RazorpayWebErrorCallback onFailure,
}) {
  _launchCheckout(options, onSuccess, onFailure);
}

Future<void> _launchCheckout(
  Map<String, dynamic> options,
  RazorpayWebSuccessCallback onSuccess,
  RazorpayWebErrorCallback onFailure,
) async {
  final loaded = await _ensureCheckoutScriptLoaded();
  final ctor = _razorpayConstructor;
  if (!loaded || ctor == null) {
    onFailure('Razorpay checkout.js could not load in browser. Check internet or ad-blocker.');
    return;
  }

  final jsOptions = _mapToPlainJsObject(options);

  jsOptions.setProperty(
    'handler'.toJS,
    ((JSObject response) {
      final typed = _RazorpayResponse(response);
      final orderId = typed.razorpayOrderId?.toDart ?? options['order_id']?.toString() ?? '';
      final paymentId = typed.razorpayPaymentId?.toDart ?? '';
      final signature = typed.razorpaySignature?.toDart ?? '';
      onSuccess(orderId, paymentId, signature);
    }).toJS,
  );

  final modal = JSObject();
  modal.setProperty(
    'ondismiss'.toJS,
    (() {
      onFailure('Payment cancelled by user.');
    }).toJS,
  );
  jsOptions.setProperty('modal'.toJS, modal);

  try {
    final instance = ctor.callAsConstructor<JSObject>(jsOptions);
    instance.callMethod(
      'on'.toJS,
      'payment.failed'.toJS,
      ((JSObject errRes) {
        final typedErr = _RazorpayErrorResponse(errRes);
        final errObj = typedErr.error;
        String msg = 'Payment failed. Please try again.';
        if (errObj != null) {
          final desc = errObj.getProperty('description'.toJS);
          final code = errObj.getProperty('code'.toJS);
          final reason = errObj.getProperty('reason'.toJS);
          final parts = <String>[];
          if (desc != null && desc.isA<JSString>() && (desc as JSString).toDart.isNotEmpty) {
            parts.add(desc.toDart);
          }
          if (code != null && code.isA<JSString>() && (code as JSString).toDart.isNotEmpty) {
            parts.add('code: ${code.toDart}');
          }
          if (reason != null && reason.isA<JSString>() && (reason as JSString).toDart.isNotEmpty) {
            parts.add('reason: ${reason.toDart}');
          }
          if (parts.isNotEmpty) msg = parts.join(' | ');
        }
        onFailure(msg);
      }).toJS,
    );
    instance.callMethod('open'.toJS);
  } catch (e) {
    onFailure('Unable to open Razorpay checkout: $e');
  }
}
