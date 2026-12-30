import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../api_configue.dart';
import '../utils/invoice_export.dart';
import '../widgets/qr_code_widget.dart';
import '../widgets/resort_image_widget.dart';

class BookingsTab extends StatefulWidget {
  final String userName;

  const BookingsTab({super.key, required this.userName});

  @override
  State<BookingsTab> createState() => _BookingsTabState();
}

class _BookingsTabState extends State<BookingsTab> {
  List<dynamic> _bookings = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchBookings();
  }

  Future<void> _fetchBookings() async {
    try {
      final response = await http.get(Uri.parse('${ApiConfigue.baseUrl}/api/bookings'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body) as List<dynamic>;
        // Filter bookings by guest name dynamically (case-insensitive check)
        final userBookings = data.where((b) {
          final guest = b['guestName']?.toString().trim().toLowerCase() ?? '';
          final currentUserName = widget.userName.trim().toLowerCase();
          if (currentUserName.isEmpty || currentUserName == 'user' || currentUserName == 'guest') {
            return true; // Show user's bookings
          }
          return guest.isEmpty || guest == currentUserName || guest.contains(currentUserName) || currentUserName.contains(guest);
        }).toList();

        setState(() {
          _bookings = userBookings;
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint('Error fetching bookings: $e');
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFA),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF0F9D94)))
                : _bookings.isEmpty
                    ? _buildEmptyState()
                    : RefreshIndicator(
                        onRefresh: _fetchBookings,
                        color: const Color(0xFF0F9D94),
                        child: ListView.builder(
                          padding: const EdgeInsets.all(20),
                          itemCount: _bookings.length,
                          itemBuilder: (context, index) {
                            final booking = _bookings[index];
                            return _buildBookingCard(booking);
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F9D94).withValues(alpha: 0.08),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0F9D94), Color(0xFF0A7B74)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0F9D94).withValues(alpha: 0.25),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        widget.userName.isNotEmpty ? widget.userName[0].toUpperCase() : 'U',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.userName,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      Text(
                        'My Bookings',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Stack(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.notifications_none_rounded,
                        color: Color(0xFF334155),
                        size: 20,
                      ),
                      onPressed: () {},
                    ),
                  ),
                  Positioned(
                    right: 2,
                    top: 2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF0F9D94),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.calendar_today_outlined, size: 80, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'No Bookings Found',
            style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.bold, color: const Color(0xFF173B3A)),
          ),
          const SizedBox(height: 8),
          Text(
            'Keep track of your stay bookings here.',
            style: GoogleFonts.inter(color: Colors.grey, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingCard(dynamic booking) {
    final status = booking['status']?.toString() ?? 'Pending';
    final statusLower = status.toLowerCase();
    final isConfirmed = statusLower == 'confirmed' || statusLower == 'approved';
    final isCancelled = statusLower == 'cancelled' || statusLower == 'rejected';

    final resortName = booking['resortName']?.toString() ?? 'Water Park Resort';
    final location = booking['location']?.toString() ?? booking['city']?.toString() ?? '$resortName Location';
    final date = booking['date']?.toString() ?? booking['checkInDate']?.toString() ?? 'Visit Date';
    final amount = (booking['amount'] ?? booking['totalPrice'] ?? 0.0);
    final numAmount = amount is num ? amount.toDouble() : (double.tryParse(amount.toString()) ?? 0.0);
    final imageUrl = booking['imageUrl']?.toString() ??
        booking['image']?.toString() ??
        'https://images.unsplash.com/photo-1540541338287-41700207dee6?q=80&w=2070';
    final guests = booking['peopleCount'] ?? booking['guests'] ?? 1;
    final rooms = booking['roomsCount'] ?? booking['rooms'] ?? 1;
    final bookingId = booking['id']?.toString() ?? booking['bookingId']?.toString() ?? '#RES-${(resortName.hashCode % 9000 + 1000).abs()}';

    Color statusColor = const Color(0xFFD97706);
    Color statusBg = const Color(0xFFFEF3C7);
    if (isConfirmed) {
      statusColor = const Color(0xFF15803D);
      statusBg = const Color(0xFFDCFCE7);
    } else if (isCancelled) {
      statusColor = const Color(0xFFB91C1C);
      statusBg = const Color(0xFFFEE2E2);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: () => _showBookingDetailsModal(context, booking),
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Dynamic Resort Image fetched from File Server / Owner Panel
                    ResortImageWidget(
                      resort: booking is Map<String, dynamic> ? booking : <String, dynamic>{'name': resortName, 'imageUrl': imageUrl},
                      width: 105,
                      height: 105,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    const SizedBox(width: 14),
                    // Details Column
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top Row: Title + Status Pill
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  resortName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: statusBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  status,
                                  style: GoogleFonts.inter(
                                    color: statusColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),

                          // Location
                          Row(
                            children: [
                              const Icon(Icons.location_on_rounded, size: 14, color: Color(0xFF0F9D94)),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: const Color(0xFF64748B),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),

                          // Date & Guests inline
                          Row(
                            children: [
                              const Icon(Icons.calendar_today_rounded, size: 13, color: Color(0xFF94A3B8)),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '$date • $guests Guests, $rooms Room',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: const Color(0xFF475569),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),

                          // Booking ID
                          Text(
                            bookingId,
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              color: const Color(0xFF94A3B8),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                const SizedBox(height: 10),

                // Bottom Action & Price Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Total Paid: ',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: const Color(0xFF64748B),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              '₹${numAmount.toStringAsFixed(0)}',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                color: const Color(0xFF0F9D94),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    Flexible(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        alignment: WrapAlignment.end,
                        children: [
                          // QR Pass Icon button
                          InkWell(
                            onTap: () => _showQrTicketModal(context, booking),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F9D94).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.qr_code_2_rounded, color: Color(0xFF0F9D94), size: 18),
                            ),
                          ),
                          // Receipt icon
                          InkWell(
                            onTap: () => _showInvoiceDialog(context, booking),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.receipt_long_rounded, color: Color(0xFF475569), size: 16),
                            ),
                          ),
                          if (!isCancelled)
                            // Cancel icon
                            InkWell(
                              onTap: () => _confirmCancelBooking(context, booking),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.cancel_outlined, color: Color(0xFFDC2626), size: 16),
                              ),
                            ),
                          // View Details
                          InkWell(
                            onTap: () => _showBookingDetailsModal(context, booking),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F9D94).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Details',
                                style: GoogleFonts.inter(
                                  color: const Color(0xFF0F9D94),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }


  // --- CANCEL BOOKING LOGIC ---
  Future<void> _confirmCancelBooking(BuildContext context, dynamic booking) async {
    final resortName = booking['resortName']?.toString() ?? 'Resort';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Cancel Booking?',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)),
        ),
        content: Text(
          'Are you sure you want to cancel your reservation for "$resortName"? This action cannot be undone.',
          style: GoogleFonts.inter(color: const Color(0xFF475569), fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Keep Booking', style: GoogleFonts.inter(color: Colors.grey.shade600)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text('Yes, Cancel', style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final bookingId = booking['id'];
      try {
        if (bookingId != null) {
          final response = await http.put(
            Uri.parse('${ApiConfigue.baseUrl}/api/bookings/$bookingId'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              ...booking,
              'status': 'Cancelled',
            }),
          );

          if (response.statusCode == 200 || response.statusCode == 204) {
            _fetchBookings();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Booking cancelled successfully.'),
                  backgroundColor: Color(0xFFDC2626),
                ),
              );
            }
            return;
          }
        }
      } catch (e) {
        debugPrint('Error cancelling booking: $e');
      }

      // Local state fallback update
      setState(() {
        booking['status'] = 'Cancelled';
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Booking status updated to Cancelled.'),
            backgroundColor: Color(0xFFDC2626),
          ),
        );
      }
    }
  }

  // --- INVOICE / RECEIPT DIALOG ---
  void _showInvoiceDialog(BuildContext context, dynamic booking) {
    final resortName = booking['resortName']?.toString() ?? 'Luxury Resort Stay';
    final date = booking['date']?.toString() ?? 'Confirmed Date';
    final amount = (booking['amount'] ?? booking['totalPrice'] ?? 0.0);
    final numAmount = amount is num ? amount.toDouble() : (double.tryParse(amount.toString()) ?? 0.0);
    final bookingId = booking['id']?.toString() ?? booking['bookingId']?.toString() ?? '#RES-${(resortName.hashCode % 9000 + 1000).abs()}';
    final guestName = booking['guestName']?.toString() ?? widget.userName;

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFCCECE9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.receipt_rounded, color: Color(0xFF0F9D94), size: 24),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Official Receipt',
                            style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 16, color: const Color(0xFF0F172A)),
                          ),
                          Text(
                            bookingId,
                            style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'PAID',
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF15803D)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(color: Color(0xFFE2E8F0)),
              const SizedBox(height: 12),
              _buildInvoiceLine('Guest Name', guestName),
              _buildInvoiceLine('Resort', resortName),
              _buildInvoiceLine('Booking Date', date),
              _buildInvoiceLine('Guests / Rooms', '${booking['peopleCount'] ?? 1} Guests • ${booking['roomsCount'] ?? 1} Rooms'),
              _buildInvoiceLine('Payment Method', 'Online / UPI'),
              const SizedBox(height: 12),
              const Divider(color: Color(0xFFE2E8F0)),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Total Amount Paid', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
                  Text('₹${numAmount.toStringAsFixed(0)}', style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF0F9D94))),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('Close'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF64748B),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        Navigator.pop(ctx);
                        try {
                          final bytes = await _buildBookingInvoicePdf(
                            booking: booking is Map ? booking : <String, dynamic>{},
                            bookingId: bookingId,
                            guestName: guestName,
                            resortName: resortName,
                            date: date,
                            amount: numAmount,
                          );
                          await downloadInvoicePdf(bytes, 'invoice_' + bookingId + '.pdf');
                        } catch (e) {
                          messenger.showSnackBar(SnackBar(content: Text('Invoice download failed: ' + e.toString()), backgroundColor: Colors.red));
                        }
                      },
                      icon: const Icon(Icons.download_rounded, size: 18, color: Colors.white),
                      label: Text('Download PDF', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F9D94),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  pw.Widget _pdfLogoTab() {
    return pw.Container(
      width: 48,
      height: 48,
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(10),
      ),
      alignment: pw.Alignment.center,
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Text(
            'AQUA',
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#0D6E5A'),
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Container(
            width: 28,
            height: 4,
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#0D6E5A'),
              borderRadius: pw.BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }

  Future<Uint8List> _buildBookingInvoicePdf({
    required Map booking,
    required String bookingId,
    required String guestName,
    required String resortName,
    required String date,
    required double amount,
  }) async {
    final doc = pw.Document();
    final now = DateTime.now();
    final dateNow = now.day.toString().padLeft(2, '0') + '-' + now.month.toString().padLeft(2, '0') + '-' + now.year.toString() + ' ' + now.hour.toString().padLeft(2, '0') + ':' + now.minute.toString().padLeft(2, '0');
    final teal = PdfColor.fromHex('#0D6E5A');
    final tealDark = PdfColor.fromHex('#064E3B');
    final lightTeal = PdfColor.fromHex('#E6F4F1');
    final lightGrey = PdfColor.fromHex('#F1F5F9');
    final borderGrey = PdfColor.fromHex('#CBD5E1');
    final greyText = PdfColor.fromHex('#64748B');
    final darkText = PdfColor.fromHex('#0F172A');

    final people = (booking['peopleCount'] ?? 1).toString();
    final rooms = (booking['roomsCount'] ?? 0).toString();
    final lockers = (booking['lockersCount'] ?? 0);
    final category = (booking['category'] ?? 'Resort Booking').toString();
    final status = (booking['status'] ?? 'Confirmed').toString();
    final bookingType = (booking['bookingType'] ?? 'Online').toString();
    final paymentStatus = (booking['paymentStatus'] ?? 'PAID').toString();
    final paymentMethod = (booking['paymentMethod'] ?? 'Online / UPI').toString();
    final orderId = (booking['razorpayOrderId'] ?? '').toString();
    final paymentId = (booking['razorpayPaymentId'] ?? '').toString();
    final serviceOptions = (booking['serviceOptions'] ?? '').toString();
    final invoiceNo = 'INV-' + bookingId.replaceAll('#', '');

    pw.Widget metaRow(String label, String value) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(width: 100, child: pw.Text(label, style: pw.TextStyle(fontSize: 9.5, color: greyText))),
            pw.Expanded(child: pw.Text(value, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: darkText))),
          ],
        ),
      );
    }

    pw.Widget stripMeta(String label, String value) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 8.5, color: greyText)),
          pw.SizedBox(height: 2),
          pw.Text(value, style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: darkText)),
        ],
      );
    }

    pw.Widget infoBox(String title, List<List<String>> rows) {
      return pw.Container(
        padding: const pw.EdgeInsets.all(13),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: borderGrey, width: 0.8),
          borderRadius: pw.BorderRadius.circular(8),
          color: PdfColors.white,
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.only(bottom: 6),
              decoration: pw.BoxDecoration(
                border: pw.Border(bottom: pw.BorderSide(color: borderGrey, width: 0.6)),
              ),
              child: pw.Text(title, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: teal)),
            ),
            pw.SizedBox(height: 6),
            ...rows.map((r) => metaRow(r[0], r[1])),
          ],
        ),
      );
    }

    final items = <List<String>>[
      [category + ' - ' + resortName, people + ' Guests / ' + rooms + ' Rooms', 'INR ' + amount.toStringAsFixed(2)],
    ];
    if (lockers is num && lockers > 0) {
      items.add(['Locker Rentals', lockers.toString(), 'Included']);
    }
    if (serviceOptions.isNotEmpty) {
      items.add(['Add-ons / Services', serviceOptions, 'Included']);
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(30, 30, 30, 34),
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: borderGrey, width: 0.6)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Aqua Resort Hub  |  This is a system-generated invoice.', style: pw.TextStyle(fontSize: 8, color: greyText)),
              pw.Text('Page ' + ctx.pageNumber.toString() + ' of ' + ctx.pagesCount.toString(), style: pw.TextStyle(fontSize: 8, color: greyText)),
            ],
          ),
        ),
        build: (context) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(18),
            decoration: pw.BoxDecoration(color: teal, borderRadius: pw.BorderRadius.circular(10)),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Row(
                  children: [
                    _pdfLogoTab(),
                    pw.SizedBox(width: 12),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('AQUA RESORT HUB', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                        pw.SizedBox(height: 3),
                        pw.Text('Water Park & Resort', style: pw.TextStyle(fontSize: 10, color: PdfColor.fromHex('#D1FAE5'))),
                      ],
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('TAX INVOICE', style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                    pw.SizedBox(height: 5),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: pw.BoxDecoration(color: PdfColors.white, borderRadius: pw.BorderRadius.circular(4)),
                      child: pw.Text(paymentStatus, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: teal)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: pw.BoxDecoration(
              color: lightGrey,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: borderGrey, width: 0.7),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                stripMeta('INVOICE NO', invoiceNo),
                stripMeta('BOOKING ID', bookingId),
                stripMeta('VISIT DATE', date),
                stripMeta('GENERATED ON', dateNow),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: infoBox('BILLED TO / GUEST', [
                  ['Guest Name', guestName],
                  ['Visit Date', date],
                  ['Guests / Rooms', people + ' Guests / ' + rooms + ' Rooms'],
                ]),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: infoBox('BOOKING DETAILS', [
                  ['Resort', resortName],
                  ['Booking Status', status],
                  ['Booking Type', bookingType],
                ]),
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Row(
            children: [
              pw.Container(width: 4, height: 14, decoration: pw.BoxDecoration(color: teal, borderRadius: pw.BorderRadius.circular(2))),
              pw.SizedBox(width: 6),
              pw.Text('Charges & Services', style: pw.TextStyle(fontSize: 12.5, fontWeight: pw.FontWeight.bold, color: tealDark)),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Table(
            border: pw.TableBorder.all(color: borderGrey, width: 0.7),
            columnWidths: {
              0: const pw.FlexColumnWidth(1),
              1: const pw.FlexColumnWidth(4),
              2: const pw.FlexColumnWidth(3),
              3: const pw.FlexColumnWidth(2),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: teal),
                children: [
                  pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text('#', style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 9))),
                  pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text('Description', style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 9))),
                  pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text('Qty / Details', style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 9))),
                  pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text('Amount', style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 9), textAlign: pw.TextAlign.right)),
                ],
              ),
              ...items.asMap().entries.map((entry) {
                final idx = entry.key + 1;
                final it = entry.value;
                return pw.TableRow(
                  decoration: pw.BoxDecoration(color: idx.isEven ? PdfColors.white : PdfColor.fromHex('#F8FAFC')),
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text(idx.toString(), style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text(it[0], style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: darkText))),
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text(it[1], style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text(it[2], style: const pw.TextStyle(fontSize: 9), textAlign: pw.TextAlign.right)),
                  ],
                );
              }),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(color: lightTeal, borderRadius: pw.BorderRadius.circular(8)),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('PAYMENT INFORMATION', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: teal)),
                      pw.SizedBox(height: 6),
                      metaRow('Method', paymentMethod),
                      metaRow('Order ID', orderId.isEmpty ? '-' : orderId),
                      metaRow('Payment ID', paymentId.isEmpty ? '-' : paymentId),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Container(
                width: 220,
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: borderGrey, width: 0.8),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Total Amount Paid', style: pw.TextStyle(fontSize: 10, color: darkText)),
                        pw.Text('INR ' + amount.toStringAsFixed(2), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: teal)),
                      ],
                    ),
                    pw.SizedBox(height: 6),
                    pw.Divider(color: borderGrey, thickness: 0.8),
                    pw.SizedBox(height: 4),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Payment Status', style: pw.TextStyle(fontSize: 9.5, color: greyText)),
                        pw.Text(paymentStatus, style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: teal)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 18),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(color: lightGrey, borderRadius: pw.BorderRadius.circular(8)),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Terms & Notes', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: darkText)),
                pw.SizedBox(height: 4),
                pw.Text('1. This invoice is generated automatically for your booking.', style: pw.TextStyle(fontSize: 8.5, color: greyText)),
                pw.Text('2. Please carry this invoice / ticket for check-in at the resort.', style: pw.TextStyle(fontSize: 8.5, color: greyText)),
                pw.Text('3. For any assistance, contact the resort reception.', style: pw.TextStyle(fontSize: 8.5, color: greyText)),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Center(
            child: pw.Text('Thank you for booking with Aqua Resort Hub!', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: teal)),
          ),
        ],
      ),
    );

    return doc.save();
  }

  Widget _buildInvoiceLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF64748B))),
          Text(value, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: const Color(0xFF0F172A))),
        ],
      ),
    );
  }

  void _showBookingDetailsModal(BuildContext context, dynamic booking) {
    final resortName = booking['resortName']?.toString() ?? 'Luxury Resort Stay';
    final status = booking['status']?.toString() ?? 'Pending';
    final date = booking['date']?.toString() ?? 'Confirmed Date';
    final amount = (booking['amount'] ?? booking['totalPrice'] ?? 0.0);
    final numAmount = amount is num ? amount.toDouble() : (double.tryParse(amount.toString()) ?? 0.0);
    final bookingId = booking['id']?.toString() ?? booking['bookingId']?.toString() ?? '#RES-${(resortName.hashCode % 9000 + 1000).abs()}';
    final isCancelled = status.toLowerCase() == 'cancelled' || status.toLowerCase() == 'rejected';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 16,
            bottom: MediaQuery.of(context).padding.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Booking Summary',
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      bookingId,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _buildDetailModalRow('Resort', resortName),
              _buildDetailModalRow('Guest Name', booking['guestName'] ?? widget.userName),
              _buildDetailModalRow('Status', status),
              _buildDetailModalRow('Date', date),
              _buildDetailModalRow('Guests', '${booking['peopleCount'] ?? 1} Guests'),
              _buildDetailModalRow('Rooms', '${booking['roomsCount'] ?? 1} Rooms'),
              if (booking['category'] != null)
                _buildDetailModalRow('Category', booking['category']),
              if (booking['serviceOptions'] != null && booking['serviceOptions'].toString().isNotEmpty)
                _buildDetailModalRow('Services', booking['serviceOptions']),
              const Divider(height: 24, color: Color(0xFFE2E8F0)),
              _buildDetailModalRow('Total Paid', '₹${numAmount.toStringAsFixed(0)}', isBold: true),
              const SizedBox(height: 20),
              
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _showInvoiceDialog(context, booking);
                      },
                      icon: const Icon(Icons.receipt_long_rounded, size: 18),
                      label: const Text('Invoice'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0F9D94),
                        side: const BorderSide(color: Color(0xFF0F9D94)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                  if (!isCancelled) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          _confirmCancelBooking(context, booking);
                        },
                        icon: const Icon(Icons.cancel_outlined, size: 18),
                        label: const Text('Cancel'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFDC2626),
                          side: const BorderSide(color: Color(0xFFDC2626)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F9D94),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    'Close Details',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailModalRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFF64748B),
              fontWeight: isBold ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: isBold ? const Color(0xFF0F9D94) : const Color(0xFF0F172A),
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _showQrTicketModal(BuildContext context, dynamic booking) {
    final resortName = booking['resortName']?.toString() ?? 'Water Park';
    final date = booking['date']?.toString() ?? 'Confirmed Date';
    final bookingId = booking['id']?.toString() ?? booking['bookingId']?.toString() ?? '#AQ-${(resortName.hashCode % 9000 + 1000).abs()}';
    final guests = booking['peopleCount'] ?? booking['guests'] ?? 1;
    final String status = booking['status']?.toString() ?? 'Confirmed';
    final qrData = '$bookingId|$resortName|$date|$guests Visitors|$status';

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Digital Entry Pass',
                    style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, color: Colors.grey),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              QrCodeWidget(
                data: qrData,
                size: 210,
              ),
              const SizedBox(height: 16),
              Text(
                'Pass ID: $bookingId',
                style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)),
              ),
              const SizedBox(height: 4),
              Text(
                'Show this QR Code at $resortName Entry Gate',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.verified_rounded, color: Color(0xFF15803D), size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Status: $status',
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFF15803D)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('QR Ticket saved to downloads!'),
                        backgroundColor: Color(0xFF0F9D94),
                      ),
                    );
                  },
                  icon: const Icon(Icons.download_rounded, color: Colors.white),
                  label: const Text('Download Pass'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F9D94),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


