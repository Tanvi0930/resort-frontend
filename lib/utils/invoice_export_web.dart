import 'dart:js_interop';
import 'dart:typed_data';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

web.Blob _pdfBlob(Uint8List bytes) {
  final parts = <JSAny>[bytes.toJS].toJS;
  return web.Blob(parts, web.BlobPropertyBag(type: 'application/pdf'));
}

Future<void> downloadInvoicePdf(Uint8List bytes, String filename) async {
  final blob = _pdfBlob(bytes);
  final url = web.URL.createObjectURL(blob);
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
  anchor.href = url;
  anchor.download = filename;
  anchor.style.display = 'none';
  web.document.body?.appendChild(anchor);
  anchor.click();
  anchor.remove();
  Future<void>.delayed(const Duration(seconds: 2), () {
    web.URL.revokeObjectURL(url);
  });
}

Future<void> openInvoicePdf(
  BuildContext context,
  Uint8List bytes,
  String filename,
) async {
  final blob = _pdfBlob(bytes);
  final url = web.URL.createObjectURL(blob);
  final opened = web.window.open(url, '_blank');
  if (opened == null) {
    // Popup blocked: fall back to direct download.
    await downloadInvoicePdf(bytes, filename);
    return;
  }
  Future<void>.delayed(const Duration(minutes: 2), () {
    web.URL.revokeObjectURL(url);
  });
}
