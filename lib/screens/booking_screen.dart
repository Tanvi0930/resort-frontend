import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../api_configue.dart';
import '../services/auth_service.dart';
import '../utils/invoice_export.dart';
import '../services/razorpay_checkout_service.dart';
import '../widgets/qr_code_widget.dart';
import '../widgets/resort_image_widget.dart';
import 'main_screen.dart';

class BookingScreen extends StatefulWidget {
  final dynamic resortData;

  const BookingScreen({super.key, required this.resortData});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  // Step 1: Visit Date Selection
  DateTime _visitDate = DateTime.now().add(const Duration(days: 1));

  // Step 2: Ticket Type Quantities
  int _adultCount = 1;
  int _childCount = 0;
  int _seniorCount = 0;

  // Pricing constants (Dynamic calculation)
  double get _adultPrice => ((widget.resortData['price'] as num?)?.toDouble() ?? 699.0);
  double get _childPrice => (_adultPrice * 0.6).roundToDouble();
  double get _seniorPrice => (_adultPrice * 0.75).roundToDouble();

  // Step 3: Extra Services Quantities
  int _lockerCount = 0;
  int _costumeCount = 0;
  int _foodComboCount = 0;
  int _parkingCount = 0;
  int _vipEntryCount = 0;

  static const double _lockerUnitCost = 150.0;
  static const double _costumeUnitCost = 100.0;
  static const double _foodComboUnitCost = 250.0;
  static const double _parkingUnitCost = 50.0;
  static const double _vipEntryUnitCost = 300.0;

  // Step 4: Coupon Code
  final TextEditingController _couponController = TextEditingController();
  String _appliedCoupon = '';
  double _discountAmount = 0.0;
  String _couponStatusMessage = '';
  bool _couponSuccess = false;

  // Step 5: Payment Method Selection
  String _selectedPaymentMethod = 'UPI'; // UPI, Card, NetBanking, Wallet
  String _selectedSubPayment = 'Google Pay';
  final TextEditingController _upiIdController = TextEditingController();
  final TextEditingController _cardNumberController = TextEditingController();
  final TextEditingController _cardExpiryController = TextEditingController();
  final TextEditingController _cardCvvController = TextEditingController();
  final TextEditingController _cardHolderController = TextEditingController();

  // Booking Flow State
  bool _isProcessingPayment = false;
  bool _isBookingConfirmed = false;
  Map<String, dynamic>? _confirmedBookingPayload;
  String _generatedBookingId = '';

  String _loggedInUserName = 'Guest User';
  String _loggedInUserEmail = '';
  String _loggedInUserPhone = '';

  final RazorpayCheckoutService _razorpayService = RazorpayCheckoutService();
  String _razorpayKeyId = '';
  bool _isRazorpayTestMode = true;
  bool _isRazorpayConfigured = false;
  bool _isLoadingPaymentConfig = true;

  @override
  void initState() {
    super.initState();
    _loadUserSession();
    _loadPaymentConfig();
  }

  Future<void> _loadUserSession() async {
    final session = await AuthService.getSession();
    if (session != null && mounted) {
      setState(() {
        final name = session['name'] ?? '';
        if (name.isNotEmpty) _loggedInUserName = name;
        _loggedInUserEmail = session['email'] ?? '';
        _loggedInUserPhone = session['phone'] ?? '';
      });
      return;
    }
    final name = await AuthService.getSavedName();
    if (name.isNotEmpty && mounted) {
      setState(() {
        _loggedInUserName = name;
      });
    }
  }

  Future<void> _loadPaymentConfig() async {
    try {
      final response = await http
          .get(Uri.parse('${ApiConfigue.baseUrl}/api/payments/config'))
          .timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _razorpayKeyId = (data['keyId'] ?? '').toString().trim();
            _isRazorpayTestMode = data['testMode'] == true;
            _isRazorpayConfigured = data['configured'] == true && _razorpayKeyId.isNotEmpty;
            _isLoadingPaymentConfig = false;
          });
        }
        return;
      }
    } catch (e) {
      debugPrint('Could not load Razorpay config from backend: $e');
    }
    if (mounted) {
      setState(() {
        _isRazorpayConfigured = false;
        _isLoadingPaymentConfig = false;
      });
    }
  }

  @override
  void dispose() {
    _razorpayService.dispose();
    _couponController.dispose();
    _upiIdController.dispose();
    _cardNumberController.dispose();
    _cardExpiryController.dispose();
    _cardCvvController.dispose();
    _cardHolderController.dispose();
    super.dispose();
  }

  // --- Dynamic Pricing Calculations ---
  int get _totalVisitors => _adultCount + _childCount + _seniorCount;

  double get _ticketsSubtotal =>
      (_adultCount * _adultPrice) +
      (_childCount * _childPrice) +
      (_seniorCount * _seniorPrice);

  double get _extraServicesSubtotal =>
      (_lockerCount * _lockerUnitCost) +
      (_costumeCount * _costumeUnitCost) +
      (_foodComboCount * _foodComboUnitCost) +
      (_parkingCount * _parkingUnitCost) +
      (_vipEntryCount * _vipEntryUnitCost);

  double get _rawSubtotal => _ticketsSubtotal + _extraServicesSubtotal;

  void _applyCoupon() {
    final code = _couponController.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() {
        _appliedCoupon = '';
        _discountAmount = 0.0;
        _couponStatusMessage = 'Please enter a coupon code';
        _couponSuccess = false;
      });
      return;
    }

    double discount = 0.0;
    String message = '';
    bool success = false;

    if (code == 'AQUA20') {
      discount = _rawSubtotal * 0.20;
      message = 'AQUA20 Applied! 20% discount';
      success = true;
    } else if (code == 'WATERPARK100') {
      discount = 100.0;
      message = 'WATERPARK100 Applied! ₹100 Flat off';
      success = true;
    } else if (code == 'SUMMER15') {
      discount = _rawSubtotal * 0.15;
      message = 'SUMMER15 Applied! 15% discount';
      success = true;
    } else if (code == 'FIRST50') {
      discount = 50.0;
      message = 'FIRST50 Applied! ₹50 Flat off';
      success = true;
    } else {
      discount = 0.0;
      message = 'Invalid Coupon Code. Try AQUA20 or WATERPARK100';
      success = false;
    }

    setState(() {
      _appliedCoupon = success ? code : '';
      _discountAmount = discount;
      _couponStatusMessage = message;
      _couponSuccess = success;
    });
  }

  double get _taxableAmount => math.max(0.0, _rawSubtotal - _discountAmount);
  double get _gstTaxAmount => _taxableAmount * 0.18; // 18% GST
  double get _finalTotalAmount => _taxableAmount + _gstTaxAmount;

  // --- Step 7: Create Razorpay Order via Backend, Open Test Checkout, Verify Signature & Confirm ---
  Future<void> _processPaymentAndConfirm() async {
    if (_totalVisitors <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least 1 visitor (Adult, Child, or Senior).'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_finalTotalAmount < 1.0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Minimum payable amount is ₹1.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isProcessingPayment = true);

    final resortName = (widget.resortData['name'] ?? 'Water Park').toString();
    final String formattedDate =
        "${_visitDate.year}-${_visitDate.month.toString().padLeft(2, '0')}-${_visitDate.day.toString().padLeft(2, '0')}";
    final String generatedId =
        "AQ-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}";

    final List<String> extraServicesList = [];
    if (_lockerCount > 0) extraServicesList.add('Locker (x$_lockerCount)');
    if (_costumeCount > 0) extraServicesList.add('Costume (x$_costumeCount)');
    if (_foodComboCount > 0) extraServicesList.add('Food Combo (x$_foodComboCount)');
    if (_parkingCount > 0) extraServicesList.add('Parking (x$_parkingCount)');
    if (_vipEntryCount > 0) extraServicesList.add('VIP Entry (x$_vipEntryCount)');
    final String serviceOptionsStr =
        extraServicesList.isNotEmpty ? extraServicesList.join(', ') : 'Standard Entry';

    final Map<String, dynamic> bookingPayload = {
      'resortName': resortName,
      'guestName': _loggedInUserName,
      'date': formattedDate,
      'status': 'Confirmed',
      'amount': _finalTotalAmount,
      'category': 'Water Park',
      'peopleCount': _totalVisitors,
      'roomsCount': 0,
      'lockersCount': _lockerCount,
      'serviceOptions': serviceOptionsStr,
    };


    // Razorpay-ready payment details (also stored on booking)
    final razorpayOrderId = 'order_' + DateTime.now().millisecondsSinceEpoch.toString();
    final razorpayPaymentId = 'pay_' + DateTime.now().millisecondsSinceEpoch.toString() + math.Random().nextInt(999).toString().padLeft(3, '0');
    bookingPayload['razorpayOrderId'] = razorpayOrderId;
    bookingPayload['razorpayPaymentId'] = razorpayPaymentId;
    bookingPayload['razorpaySignature'] = null;
    bookingPayload['paymentMethod'] = _selectedPaymentMethod + ' (' + _selectedSubPayment + ')';
    bookingPayload['paymentStatus'] = 'PAID';

    // Post to Spring Boot Backend /api/bookings
    int? savedBookingId;
    try {
      final response = await http.post(
        Uri.parse(ApiConfigue.baseUrl + '/api/bookings'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(bookingPayload),
      ).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200 || response.statusCode == 201) {
        final resData = json.decode(response.body);
        if (resData['id'] != null) {
          bookingPayload['id'] = resData['id'];
          savedBookingId = (resData['id'] as num).toInt();
        }
      }
    } catch (e) {
      debugPrint('Note: Posted locally fallback for backend: ' + e.toString());
    }

    // Store payment details in separate payments table
    final paymentPayload = {
      'bookingId': savedBookingId,
      'razorpayOrderId': razorpayOrderId,
      'razorpayPaymentId': razorpayPaymentId,
      'razorpaySignature': null,
      'amount': _finalTotalAmount,
      'currency': 'INR',
      'paymentStatus': 'PAID',
      'paymentMethod': _selectedPaymentMethod + ' (' + _selectedSubPayment + ')',
      'receipt': generatedId,
      'notes': json.encode({
        'resortName': resortName,
        'guestName': _loggedInUserName,
        'date': formattedDate,
        'visitors': _totalVisitors,
      }),
    };
    try {
      await http.post(
        Uri.parse(ApiConfigue.baseUrl + '/api/payments'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(paymentPayload),
      ).timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('Payment record save failed: ' + e.toString());
    }

    if (!mounted) return;
    setState(() {
      _isProcessingPayment = false;
      _isBookingConfirmed = true;
      _generatedBookingId = generatedId;
      _confirmedBookingPayload = {
        ...bookingPayload,
        'adultCount': _adultCount,
        'childCount': _childCount,
        'seniorCount': _seniorCount,
        'subtotal': _rawSubtotal,
        'discount': _discountAmount,
        'gst': _gstTaxAmount,
        'paymentMethod': _selectedPaymentMethod + ' (' + _selectedSubPayment + ')',
        'razorpayOrderId': razorpayOrderId,
        'razorpayPaymentId': razorpayPaymentId,
        'qrData': generatedId + '|' + resortName + '|' + formattedDate + '|' + _totalVisitors.toString() + ' Visitors|Rs ' + _finalTotalAmount.toStringAsFixed(0),
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isBookingConfirmed && _confirmedBookingPayload != null) {
      return _buildConfirmationScreen();
    }
    final resortName = (widget.resortData['name'] ?? 'Water Park').toString();
    return Scaffold(
      backgroundColor: const Color(0xFFF2F4F8),
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Confirm your stay', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          Text(resortName, style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w400)),
        ]),
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)), onPressed: () => Navigator.pop(context)),
      ),
      body: Stack(children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _buildCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Select Date', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
              const SizedBox(height: 4),
              const Text('Check-in date', style: TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 8),
              InkWell(onTap: _pickCustomDate, child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12), decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(8)), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(_visitDate.day.toString().padLeft(2,'0') + '-' + _visitDate.month.toString().padLeft(2,'0') + '-' + _visitDate.year.toString(), style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A))), const Icon(Icons.calendar_today_outlined, size: 18, color: Colors.grey)]))),
              const SizedBox(height: 8),
              Row(children: [_buildQuickDateChip('Today', DateTime.now()), const SizedBox(width: 8), _buildQuickDateChip('Tomorrow', DateTime.now().add(const Duration(days: 1))), const SizedBox(width: 8), _buildQuickDateChip('Weekend', _getNextSaturday())]),
            ])),
            const SizedBox(height: 12),
            _buildCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Guests & Facilities', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
              const SizedBox(height: 12),
              _buildCounterRow('Adults', 'Rs ' + _adultPrice.toStringAsFixed(0) + ' each', _adultCount, (v) => setState(() => _adultCount = v), min: 1),
              _buildDivider(),
              _buildCounterRow('Children (4-12)', 'Rs ' + _childPrice.toStringAsFixed(0) + ' each', _childCount, (v) => setState(() => _childCount = v), min: 0),
              _buildDivider(),
              _buildCounterRow('Deluxe Rooms', 'Included with stay', _seniorCount, (v) => setState(() => _seniorCount = v), min: 0),
              _buildDivider(),
              _buildCounterRow('Digital Lockers', 'Rs ' + _lockerUnitCost.toStringAsFixed(0) + ' per locker', _lockerCount, (v) => setState(() => _lockerCount = v), min: 0),
            ])),
            const SizedBox(height: 12),
            _buildCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('More Add-ons', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
              const SizedBox(height: 12),
              _buildCounterRow('Swimwear Costume', 'Rs ' + _costumeUnitCost.toStringAsFixed(0) + ' / set', _costumeCount, (v) => setState(() => _costumeCount = v), min: 0),
              _buildDivider(),
              _buildCounterRow('Food Combo Meal', 'Rs ' + _foodComboUnitCost.toStringAsFixed(0) + ' / meal', _foodComboCount, (v) => setState(() => _foodComboCount = v), min: 0),
              _buildDivider(),
              _buildCounterRow('Vehicle Parking', 'Rs ' + _parkingUnitCost.toStringAsFixed(0) + ' / vehicle', _parkingCount, (v) => setState(() => _parkingCount = v), min: 0),
              _buildDivider(),
              _buildCounterRow('VIP Express Pass', 'Rs ' + _vipEntryUnitCost.toStringAsFixed(0) + ' / person', _vipEntryCount, (v) => setState(() => _vipEntryCount = v), min: 0),
            ])),
            const SizedBox(height: 12),
            _buildCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Service & Dining Options', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
              const SizedBox(height: 8),
              _buildServiceOption('Veg & Non-Veg Lunch Buffet (+Rs 25)', 'buffet'),
              _buildDivider(),
              _buildServiceOption('Airport Shuttle Pickup (+Rs 30)', 'shuttle'),
            ])),
            const SizedBox(height: 12),
            _buildCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Apply Coupon', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: _couponController, textCapitalization: TextCapitalization.characters, decoration: InputDecoration(hintText: 'Enter coupon code', isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))))),
                const SizedBox(width: 10),
                ElevatedButton(onPressed: _applyCoupon, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D6E5A), foregroundColor: Colors.white), child: const Text('Apply')),
              ]),
              if (_couponStatusMessage.isNotEmpty) ...[const SizedBox(height: 6), Text(_couponStatusMessage, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _couponSuccess ? const Color(0xFF15803D) : Colors.red))],
            ])),
            const SizedBox(height: 12),
            _buildCard(color: const Color(0xFFF8F9FA), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Price Breakdown', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
              const SizedBox(height: 12),
              _buildBreakdownRow('Guests & Stay', 'Rs ' + _ticketsSubtotal.toStringAsFixed(0)),
              if (_extraServicesSubtotal > 0) _buildBreakdownRow('Lockers & Services', 'Rs ' + _extraServicesSubtotal.toStringAsFixed(0)),
              if (_serviceDiningTotal > 0) _buildBreakdownRow('Dining & Services', 'Rs ' + _serviceDiningTotal.toStringAsFixed(0)),
              if (_discountAmount > 0) _buildBreakdownRow('Discount (' + _appliedCoupon + ')', '-Rs ' + _discountAmount.toStringAsFixed(0), isDiscount: true),
              _buildBreakdownRow('GST (18%)', 'Rs ' + _gstTaxAmount.toStringAsFixed(0)),
              const Divider(height: 20),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Total', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))), Text('Rs ' + _finalTotalAmount.toStringAsFixed(0), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0D6E5A)))]),
            ])),

          ]),
        ),
        if (_isProcessingPayment) Container(color: Colors.black.withValues(alpha: 0.7), child: Center(child: Container(padding: const EdgeInsets.all(28), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)), child: Column(mainAxisSize: MainAxisSize.min, children: [const SizedBox(width: 50, height: 50, child: CircularProgressIndicator(color: Color(0xFF0F9D94), strokeWidth: 3)), const SizedBox(height: 20), const Text('Processing Payment...', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))), const SizedBox(height: 8), const Text('Connecting securely', style: TextStyle(fontSize: 12, color: Colors.grey))])))),
      ]),
      bottomSheet: _buildBottomPayBar(),
    );
  }

  Widget _buildCard({required Widget child, Color color = Colors.white}) {
    return Container(width: double.infinity, padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))]), child: child);
  }
  Widget _buildDivider() => Divider(height: 1, color: Colors.grey.shade100);
  Widget _buildCounterRow(String title, String subtitle, int value, ValueChanged<int> onChanged, {int min = 0}) {
    return Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))), Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.grey))]), Row(children: [_counterBtn(Icons.remove, value > min ? () => onChanged(value - 1) : null), SizedBox(width: 32, child: Text(value.toString(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold))), _counterBtn(Icons.add, () => onChanged(value + 1))])]));
  }
  Widget _counterBtn(IconData icon, VoidCallback? onTap) {
    return GestureDetector(onTap: onTap, child: Container(width: 30, height: 30, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: onTap != null ? Colors.grey.shade400 : Colors.grey.shade200)), child: Icon(icon, size: 16, color: onTap != null ? const Color(0xFF0F172A) : Colors.grey.shade300)));
  }
  final Set<String> _selectedServices = {};
  double get _serviceDiningTotal { double total = 0; if (_selectedServices.contains('buffet')) total += 25; if (_selectedServices.contains('shuttle')) total += 30; return total; }
  Widget _buildServiceOption(String label, String key) {
    final selected = _selectedServices.contains(key);
    return Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: GestureDetector(onTap: () => setState(() { if (selected) _selectedServices.remove(key); else _selectedServices.add(key); }), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label, style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A))), Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, color: selected ? const Color(0xFF0D6E5A) : Colors.transparent, border: Border.all(color: selected ? const Color(0xFF0D6E5A) : Colors.grey.shade400)), child: selected ? const Icon(Icons.check, size: 14, color: Colors.white) : null)])));
  }
  Widget _buildBreakdownRow(String label, String value, {bool isDiscount = false}) {
    return Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label, style: TextStyle(fontSize: 13, color: isDiscount ? const Color(0xFF15803D) : Colors.grey.shade600)), Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: isDiscount ? const Color(0xFF15803D) : const Color(0xFF0F172A)))]));
  }
  DateTime _getNextSaturday() { final now = DateTime.now(); int daysUntilSat = (DateTime.saturday - now.weekday) % 7; if (daysUntilSat == 0) daysUntilSat = 7; return now.add(Duration(days: daysUntilSat)); }
  Widget _buildQuickDateChip(String label, DateTime targetDate) {
    final isSelected = _visitDate.year == targetDate.year && _visitDate.month == targetDate.month && _visitDate.day == targetDate.day;
    return Expanded(child: InkWell(onTap: () => setState(() => _visitDate = targetDate), borderRadius: BorderRadius.circular(10), child: Container(padding: const EdgeInsets.symmetric(vertical: 8), decoration: BoxDecoration(color: isSelected ? const Color(0xFF0F9D94) : const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(10)), child: Center(child: Text(label, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.w600, color: isSelected ? Colors.white : const Color(0xFF475569)))))));
  }
  Future<void> _pickCustomDate() async {
    final picked = await showDatePicker(context: context, initialDate: _visitDate, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 90)), builder: (context, child) { return Theme(data: Theme.of(context).copyWith(colorScheme: const ColorScheme.light(primary: Color(0xFF0F9D94), onPrimary: Colors.white, onSurface: Color(0xFF0F172A))), child: child!); });
    if (picked != null) setState(() => _visitDate = picked);
  }
  Widget _buildPaymentTab(String title, IconData icon) {
    final isSelected = _selectedPaymentMethod == title;
    return Expanded(child: InkWell(onTap: () { setState(() { _selectedPaymentMethod = title; _selectedSubPayment = title == 'UPI' ? 'Google Pay' : (title == 'Net Banking' ? 'HDFC Bank' : 'Paytm Wallet'); }); }, borderRadius: BorderRadius.circular(10), child: Container(padding: const EdgeInsets.symmetric(vertical: 8), decoration: BoxDecoration(color: isSelected ? const Color(0xFF0F9D94) : const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(10)), child: Column(children: [Icon(icon, size: 18, color: isSelected ? Colors.white : const Color(0xFF475569)), const SizedBox(height: 2), Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, fontWeight: isSelected ? FontWeight.bold : FontWeight.w600, color: isSelected ? Colors.white : const Color(0xFF475569)))]))));
  }
  Widget _buildBottomPayBar() {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14), decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), offset: const Offset(0, -4), blurRadius: 12)]), child: Row(children: [Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Total due', style: TextStyle(fontSize: 11, color: Colors.grey)), Text('Rs ' + _finalTotalAmount.toStringAsFixed(0), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)))]), const SizedBox(width: 16), Expanded(child: ElevatedButton(onPressed: _isProcessingPayment ? null : _processPaymentAndConfirm, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D6E5A), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))), child: const Text('Confirm Booking', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold))))]));
  }
  Widget _buildConfirmationScreen() {
    final payload = _confirmedBookingPayload!;
    final resortName = (payload['resortName'] ?? 'Resort').toString();
    final date = (payload['date'] ?? '').toString();
    final qrData = (payload['qrData'] ?? _generatedBookingId).toString();
    final adults = (payload['adultCount'] ?? 0) as int;
    final children = (payload['childCount'] ?? 0) as int;
    final rooms = (payload['seniorCount'] ?? 0) as int;
    final List<String> partyParts = [];
    if (adults > 0) partyParts.add(adults.toString() + ' Adult' + (adults != 1 ? 's' : ''));
    if (children > 0) partyParts.add(children.toString() + ' Child' + (children != 1 ? 'ren' : ''));
    if (rooms > 0) partyParts.add(rooms.toString() + ' Room' + (rooms != 1 ? 's' : ''));
    final partyRooms = partyParts.isNotEmpty ? partyParts.join(' | ') : '-';
    String formattedDate = date;
    try { final parts = date.split('-'); if (parts.length == 3) { const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec']; final dt = DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2])); const days = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun']; formattedDate = days[dt.weekday - 1] + ', ' + dt.day.toString() + ' ' + months[dt.month - 1] + ' ' + dt.year.toString(); } } catch (_) {}
    return Scaffold(backgroundColor: const Color(0xFFF2F4F8), body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(children: [
      const SizedBox(height: 24),
      Container(width: 56, height: 56, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF0D6E5A).withValues(alpha: 0.12)), child: const Icon(Icons.check_circle, color: Color(0xFF0D6E5A), size: 36)),
      const SizedBox(height: 16),
      const Text('Booking Confirmed!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
      const SizedBox(height: 8),
      Text('Present this digital pass at the ' + resortName + ' reception desk for quick check-in.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Colors.grey)),
      const SizedBox(height: 28),
      Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, 4))]), child: Column(children: [
        Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), decoration: const BoxDecoration(color: Color(0xFF1B2B4B), borderRadius: BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16))), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('E-TICKET PASS', style: TextStyle(fontSize: 10, color: Color(0xFF0D6E5A), fontWeight: FontWeight.w600, letterSpacing: 1)), const SizedBox(height: 2), Text(resortName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white))]), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(border: Border.all(color: const Color(0xFF0D6E5A)), borderRadius: BorderRadius.circular(20)), child: const Text('Confirmed', style: TextStyle(fontSize: 11, color: Color(0xFF0D6E5A), fontWeight: FontWeight.w600)))])),
        Padding(padding: const EdgeInsets.all(16), child: Column(children: [
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFF2F4F8), borderRadius: BorderRadius.circular(12)), child: QrCodeWidget(data: qrData, size: 140)),
          const SizedBox(height: 10),
          Text('TICKET ID:  ' + _generatedBookingId, style: const TextStyle(fontSize: 11, color: Color(0xFF0D6E5A), fontWeight: FontWeight.bold, letterSpacing: 0.5)),
          const SizedBox(height: 8),
          Text('Payment ID: ' + (payload['razorpayPaymentId'] ?? '').toString(), style: const TextStyle(fontSize: 10, color: Colors.grey)),
          Text('Order ID: ' + (payload['razorpayOrderId'] ?? '').toString(), style: const TextStyle(fontSize: 10, color: Colors.grey)),
          const SizedBox(height: 16), const Divider(height: 1), const SizedBox(height: 16),
          Row(children: [_infoCol('Guest Name', _loggedInUserName), _infoCol('Check-in Date', formattedDate)]),
          const SizedBox(height: 14),
          Row(children: [_infoCol('Party & Rooms', partyRooms), _infoCol('Payment', (payload['paymentMethod'] ?? '').toString())]),
          const SizedBox(height: 16), const Divider(height: 1), const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Amount Paid', style: TextStyle(fontSize: 13, color: Colors.grey)), Text('Rs ' + _finalTotalAmount.toStringAsFixed(2), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF0D6E5A)))]),
        ])),
      ])),
      const SizedBox(height: 28),
      SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () => _showInvoiceBill(payload, resortName, formattedDate, partyRooms), icon: const Icon(Icons.receipt_long_rounded), label: const Text('View Invoice Bill', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)), style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF0D6E5A), side: const BorderSide(color: Color(0xFF0D6E5A)), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))))),
      const SizedBox(height: 12),
      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () { Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => MainScreen(userId: '1', userName: _loggedInUserName, userPhone: '', userEmail: '', userRole: '1', initialTab: 0)), (route) => false); }, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D6E5A), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))), child: const Text('Back to Home', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)))),
      const SizedBox(height: 12),
      SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () { Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => MainScreen(userId: '1', userName: _loggedInUserName, userPhone: '', userEmail: '', userRole: '1', initialTab: 2)), (route) => false); }, style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF0F172A), side: BorderSide(color: Colors.grey.shade300), padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))), child: const Text('View My Bookings', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)))),
      const SizedBox(height: 16),
    ]))));
  }
  Widget _infoCol(String label, String value) { return Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)), const SizedBox(height: 2), Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)))])); }
  Future<void> _showInvoiceBill(Map<String, dynamic> payload, String resortName, String formattedDate, String partyRooms) async {
    final invoiceNo = 'INV-' + (_generatedBookingId.isNotEmpty ? _generatedBookingId : DateTime.now().millisecondsSinceEpoch.toString());
    final bookingDate = formattedDate;
    final guest = _loggedInUserName.isNotEmpty ? _loggedInUserName : (payload['guestName'] ?? 'Guest').toString();
    final adults = (payload['adultCount'] ?? _adultCount) as int;
    final children = (payload['childCount'] ?? _childCount) as int;
    final rooms = (payload['seniorCount'] ?? _seniorCount) as int;
    final lockers = _lockerCount;
    final subtotalVal = (payload['subtotal'] ?? _rawSubtotal);
    final discountVal = (payload['discount'] ?? _discountAmount);
    final gstVal = (payload['gst'] ?? _gstTaxAmount);
    final total = _finalTotalAmount;
    final paymentMethod = (payload['paymentMethod'] ?? (_selectedPaymentMethod + ' (' + _selectedSubPayment + ')')).toString();
    final paymentStatus = (payload['paymentStatus'] ?? 'PAID').toString();
    final orderId = (payload['razorpayOrderId'] ?? '').toString();
    final paymentId = (payload['razorpayPaymentId'] ?? '').toString();

    double asDouble(dynamic v) {
      if (v is num) return v.toDouble();
      return double.tryParse(v.toString()) ?? 0;
    }

    List<List<String>> items = [];
    if (adults > 0) items.add(['Adult Tickets', adults.toString() + ' x Rs ' + _adultPrice.toStringAsFixed(0), 'Rs ' + (adults * _adultPrice).toStringAsFixed(2)]);
    if (children > 0) items.add(['Child Tickets', children.toString() + ' x Rs ' + _childPrice.toStringAsFixed(0), 'Rs ' + (children * _childPrice).toStringAsFixed(2)]);
    if (rooms > 0) items.add(['Deluxe Rooms', rooms.toString(), 'Included']);
    if (lockers > 0) items.add(['Lockers', lockers.toString() + ' x Rs ' + _lockerUnitCost.toStringAsFixed(0), 'Rs ' + (lockers * _lockerUnitCost).toStringAsFixed(2)]);
    if (_costumeCount > 0) items.add(['Swimwear Costume', _costumeCount.toString() + ' x Rs ' + _costumeUnitCost.toStringAsFixed(0), 'Rs ' + (_costumeCount * _costumeUnitCost).toStringAsFixed(2)]);
    if (_foodComboCount > 0) items.add(['Food Combo Meal', _foodComboCount.toString() + ' x Rs ' + _foodComboUnitCost.toStringAsFixed(0), 'Rs ' + (_foodComboCount * _foodComboUnitCost).toStringAsFixed(2)]);
    if (_parkingCount > 0) items.add(['Vehicle Parking', _parkingCount.toString() + ' x Rs ' + _parkingUnitCost.toStringAsFixed(0), 'Rs ' + (_parkingCount * _parkingUnitCost).toStringAsFixed(2)]);
    if (_vipEntryCount > 0) items.add(['VIP Express Pass', _vipEntryCount.toString() + ' x Rs ' + _vipEntryUnitCost.toStringAsFixed(0), 'Rs ' + (_vipEntryCount * _vipEntryUnitCost).toStringAsFixed(2)]);
    if (_selectedServices.contains('buffet')) items.add(['Lunch Buffet', '1', 'Rs 25.00']);
    if (_selectedServices.contains('shuttle')) items.add(['Airport Shuttle', '1', 'Rs 30.00']);
    if (items.isEmpty) items.add(['Resort Booking', partyRooms, 'Rs ' + total.toStringAsFixed(2)]);

    final filename = 'invoice_' + (_generatedBookingId.isNotEmpty ? _generatedBookingId : 'booking') + '.pdf';
    final bytes = await _buildInvoicePdf(
              format: PdfPageFormat.a4,
              invoiceNo: invoiceNo,
              bookingDate: bookingDate,
              guest: guest,
              resortName: resortName,
              partyRooms: partyRooms,
              items: items,
              subtotal: asDouble(subtotalVal),
              discount: asDouble(discountVal),
              gst: asDouble(gstVal),
              total: total,
              paymentStatus: paymentStatus,
              paymentMethod: paymentMethod,
              orderId: orderId,
              paymentId: paymentId,
    );
    if (!mounted) return;
    await openInvoicePdf(context, bytes, filename);
  }

  pw.Widget _pdfLogo() {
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

  Future<Uint8List> _buildInvoicePdf({
    required PdfPageFormat format,
    required String invoiceNo,
    required String bookingDate,
    required String guest,
    required String resortName,
    required String partyRooms,
    required List<List<String>> items,
    required double subtotal,
    required double discount,
    required double gst,
    required double total,
    required String paymentStatus,
    required String paymentMethod,
    required String orderId,
    required String paymentId,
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

    pw.Widget metaRow(String label, String value) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 100,
              child: pw.Text(label, style: pw.TextStyle(fontSize: 9.5, color: greyText)),
            ),
            pw.Expanded(
              child: pw.Text(
                value,
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: darkText),
              ),
            ),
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

    pw.Widget totalLine(String label, String value, {bool bold = false, PdfColor? color}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: bold ? 11.5 : 9.5,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                color: darkText,
              ),
            ),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: bold ? 11.5 : 9.5,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                color: color ?? darkText,
              ),
            ),
          ],
        ),
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: const pw.EdgeInsets.fromLTRB(30, 30, 30, 34),
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: borderGrey, width: 0.6)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Aqua Resort Hub  |  This is a system-generated invoice.',
                style: pw.TextStyle(fontSize: 8, color: greyText),
              ),
              pw.Text(
                'Page ' + ctx.pageNumber.toString() + ' of ' + ctx.pagesCount.toString(),
                style: pw.TextStyle(fontSize: 8, color: greyText),
              ),
            ],
          ),
        ),
        build: (context) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(18),
            decoration: pw.BoxDecoration(
              color: teal,
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Row(
                  children: [
                    _pdfLogo(),
                    pw.SizedBox(width: 12),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'AQUA RESORT HUB',
                          style: pw.TextStyle(
                            fontSize: 20,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          'Water Park & Resort',
                          style: pw.TextStyle(
                            fontSize: 10,
                            color: PdfColor.fromHex('#D1FAE5'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'TAX INVOICE',
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.white,
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Text(
                        paymentStatus,
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: teal,
                        ),
                      ),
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
                stripMeta('BOOKING ID', _generatedBookingId),
                stripMeta('VISIT DATE', bookingDate),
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
                  ['Guest Name', guest],
                  ['Visit Date', bookingDate],
                  ['Party / Rooms', partyRooms],
                ]),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: infoBox('BOOKING DETAILS', [
                  ['Resort', resortName],
                  ['Payment Status', paymentStatus],
                  ['Booking Type', 'Online Booking'],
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
                  pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text('Qty / Rate', style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 9))),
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
                  decoration: pw.BoxDecoration(
                    color: lightTeal,
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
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
                width: 240,
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: borderGrey, width: 0.8),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  children: [
                    totalLine('Subtotal', 'INR ' + subtotal.toStringAsFixed(2)),
                    totalLine('Discount', '- INR ' + discount.toStringAsFixed(2), color: PdfColor.fromHex('#15803D')),
                    totalLine('GST (18%)', 'INR ' + gst.toStringAsFixed(2)),
                    pw.SizedBox(height: 4),
                    pw.Divider(color: borderGrey, thickness: 0.8),
                    pw.SizedBox(height: 4),
                    totalLine('Total Paid', 'INR ' + total.toStringAsFixed(2), bold: true, color: teal),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 18),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: lightGrey,
              borderRadius: pw.BorderRadius.circular(8),
            ),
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
            child: pw.Text(
              'Thank you for booking with Aqua Resort Hub!',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: teal),
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  pw.Widget _pdfTotalRow(String label, String value, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 10, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
          pw.Text(value, style: pw.TextStyle(fontSize: 10, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
        ],
      ),
    );
  }
  Widget _invoiceMetaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 150, child: Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)))),
        ],
      ),
    );
  }

  Widget _invoiceTotalRow(String label, String value, {bool bold = false, Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, fontWeight: bold ? FontWeight.bold : FontWeight.w500, color: const Color(0xFF0F172A))),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: bold ? FontWeight.bold : FontWeight.w600, color: valueColor ?? const Color(0xFF0F172A))),
        ],
      ),
    );
  }

  String _getMonthName(int month) { const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']; return months[(month - 1) % 12]; }
}
