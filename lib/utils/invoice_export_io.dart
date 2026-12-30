import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

Future<void> downloadInvoicePdf(Uint8List bytes, String filename) async {
  try {
    await Printing.sharePdf(bytes: bytes, filename: filename);
  } catch (_) {
    await Printing.layoutPdf(
      onLayout: (format) async => bytes,
      name: filename,
    );
  }
}

Future<void> openInvoicePdf(
  BuildContext context,
  Uint8List bytes,
  String filename,
) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(
          title: const Text('Invoice Bill'),
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF0F172A),
          elevation: 0.5,
        ),
        body: PdfPreview(
          canChangeOrientation: false,
          canChangePageFormat: false,
          allowPrinting: true,
          allowSharing: true,
          canDebug: false,
          pdfFileName: filename,
          build: (format) async => bytes,
        ),
      ),
    ),
  );
}
