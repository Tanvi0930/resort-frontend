typedef RazorpayWebSuccessCallback = void Function(
  String orderId,
  String paymentId,
  String signature,
);
typedef RazorpayWebErrorCallback = void Function(String message);

void openRazorpayWebCheckout({
  required Map<String, dynamic> options,
  required RazorpayWebSuccessCallback onSuccess,
  required RazorpayWebErrorCallback onFailure,
}) {
  onFailure('Razorpay Web Checkout is only available in browser builds.');
}
