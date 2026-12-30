import 'dart:typed_data';
import 'package:flutter/widgets.dart';

import 'invoice_export_io.dart'
    if (dart.library.js_interop) 'invoice_export_web.dart' as impl;

Future<void> downloadInvoicePdf(Uint8List bytes, String filename) =>
    impl.downloadInvoicePdf(bytes, filename);

Future<void> openInvoicePdf(
  BuildContext context,
  Uint8List bytes,
  String filename,
) =>
    impl.openInvoicePdf(context, bytes, filename);
