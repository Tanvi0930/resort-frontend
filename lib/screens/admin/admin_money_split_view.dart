import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;

import '../../api_configue.dart';

class AdminMoneySplitView extends StatefulWidget {
  const AdminMoneySplitView({super.key});

  @override
  State<AdminMoneySplitView> createState() => _AdminMoneySplitViewState();
}

class _AdminMoneySplitViewState extends State<AdminMoneySplitView> {
  bool _loading = true;
  String? _error;
  double _adminPercent = 20;
  double _ownerPercent = 80;
  final TextEditingController _adminPercentController = TextEditingController();
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _transactions = [];
  String _statusFilter = 'All';
  DateTime? _fromDate;
  DateTime? _toDate;
  bool _savingSettings = false;

  String _inr(num value) {
    final neg = value < 0;
    final s = value.abs().toStringAsFixed(2);
    final parts = s.split('.');
    final intPart = parts[0];
    String grouped;
    if (intPart.length <= 3) {
      grouped = intPart;
    } else {
      final last3 = intPart.substring(intPart.length - 3);
      final rest = intPart.substring(0, intPart.length - 3);
      final chars = rest.split('');
      final buf = StringBuffer();
      for (int i = 0; i < chars.length; i++) {
        buf.write(chars[i]);
        final posFromEnd = chars.length - i;
        if (posFromEnd > 1 && posFromEnd % 2 == 1) buf.write(',');
      }
      grouped = '${buf.toString()},$last3';
    }
    return '₹${neg ? '-' : ''}$grouped.${parts[1]}';
  }

  String _fmtDate(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final day = d.day.toString().padLeft(2, '0');
    return '$day ${months[d.month - 1]} ${d.year}';
  }

  String _apiDate(DateTime d) {
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _adminPercentController.dispose();
    super.dispose();
  }

  String get _baseUrl => ApiConfigue.baseUrl.replaceAll(' ', '');

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Future.wait([_fetchSettings(), _fetchSummary(), _fetchTransactions()]);
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _fetchSettings() async {
    final res = await http.get(Uri.parse('$_baseUrl/api/money-split/settings'));
    if (res.statusCode != 200) throw Exception('Failed to load settings');
    final data = jsonDecode(res.body);
    _adminPercent = (data['adminCommissionPercent'] as num?)?.toDouble() ?? 20;
    _ownerPercent = (data['ownerCommissionPercent'] as num?)?.toDouble() ?? (100 - _adminPercent);
    _adminPercentController.text = _adminPercent.toStringAsFixed(_adminPercent % 1 == 0 ? 0 : 2);
  }

  Future<void> _fetchSummary() async {
    final res = await http.get(Uri.parse('$_baseUrl/api/money-split/summary'));
    if (res.statusCode != 200) throw Exception('Failed to load summary');
    _summary = Map<String, dynamic>.from(jsonDecode(res.body));
  }

  Future<void> _fetchTransactions() async {
    final params = <String, String>{};
    if (_statusFilter != 'All') params['status'] = _statusFilter;
    if (_fromDate != null) params['from'] = _apiDate(_fromDate!);
    if (_toDate != null) params['to'] = _apiDate(_toDate!);
    final uri = Uri.parse('$_baseUrl/api/money-split/transactions').replace(queryParameters: params.isEmpty ? null : params);
    final res = await http.get(uri);
    if (res.statusCode != 200) throw Exception('Failed to load transactions');
    final list = jsonDecode(res.body) as List<dynamic>;
    _transactions = list.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> _saveSettings() async {
    final raw = _adminPercentController.text.trim();
    final value = double.tryParse(raw);
    if (value == null || value < 0 || value > 100) {
      _showSnack('Enter a valid admin commission between 0 and 100.', isError: true);
      return;
    }
    setState(() => _savingSettings = true);
    try {
      final res = await http.put(
        Uri.parse('$_baseUrl/api/money-split/settings'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'adminCommissionPercent': value}),
      );
      if (res.statusCode != 200) {
        final body = jsonDecode(res.body);
        throw Exception(body['message'] ?? 'Failed to save settings');
      }
      final data = jsonDecode(res.body);
      _adminPercent = (data['adminCommissionPercent'] as num).toDouble();
      _ownerPercent = (data['ownerCommissionPercent'] as num).toDouble();
      _adminPercentController.text = _adminPercent.toStringAsFixed(_adminPercent % 1 == 0 ? 0 : 2);
      await _fetchSummary();
      await _fetchTransactions();
      if (mounted) _showSnack('Commission settings updated. Pending splits recalculated.');
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _savingSettings = false);
    }
  }

  Future<void> _markSettlement(Map<String, dynamic> tx, String settlementStatus) async {
    try {
      final res = await http.put(
        Uri.parse('$_baseUrl/api/money-split/transactions/${tx['id']}/settlement'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'settlementStatus': settlementStatus}),
      );
      if (res.statusCode != 200) {
        final body = jsonDecode(res.body);
        throw Exception(body['message'] ?? 'Failed to update settlement');
      }
      await _fetchSummary();
      await _fetchTransactions();
      if (mounted) setState(() {});
      _showSnack('Settlement marked as $settlementStatus.');
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red.shade600 : const Color(0xFF0F4C43),
    ));
  }

  Future<void> _pickDate({required bool from}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (from ? _fromDate : _toDate) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() {
      if (from) {
        _fromDate = picked;
      } else {
        _toDate = picked;
      }
    });
    await _fetchTransactions();
    if (mounted) setState(() {});
  }

  double _num(dynamic v) => (v as num?)?.toDouble() ?? 0.0;

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF0F4C43)));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 40),
            const SizedBox(height: 12),
            Text('Failed to load Money Split data', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _loadAll, child: const Text('Retry')),
          ]),
        ),
      );
    }

    final totalRevenue = _num(_summary['totalRevenue']);
    final totalBookings = (_summary['totalBookings'] as num?)?.toInt() ?? 0;
    final adminTotal = _num(_summary['adminTotalEarnings']);
    final ownerTotal = _num(_summary['ownerTotalEarnings']);
    final pendingOwner = _num(_summary['pendingOwnerPayments']);
    final completedSettlements = _num(_summary['completedSettlements']);

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _buildHeader(),
          const SizedBox(height: 20),
          _buildSummaryGrid(totalRevenue, totalBookings, adminTotal, ownerTotal),
          const SizedBox(height: 20),
          LayoutBuilder(builder: (context, c) {
            final wide = c.maxWidth > 900;
            if (wide) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 5, child: _buildCommissionSettings()),
                const SizedBox(width: 16),
                Expanded(flex: 5, child: _buildEarningsOverview(adminTotal, ownerTotal, pendingOwner, completedSettlements, totalRevenue)),
              ]);
            }
            return Column(children: [
              _buildCommissionSettings(),
              const SizedBox(height: 16),
              _buildEarningsOverview(adminTotal, ownerTotal, pendingOwner, completedSettlements, totalRevenue),
            ]);
          }),
          const SizedBox(height: 20),
          _buildTransactionsCard(),
        ]),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(children: [
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFF0F4C43)),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Merchant Settlement', style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.w700, color: const Color(0xFF1E2D27))),
          Text('Revenue split with Razorpay fees, GST & tax deductions before owner settlement', style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade600)),
        ]),
      ),
      IconButton(onPressed: _loadAll, tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded, color: Color(0xFF0F4C43))),
    ]);
  }

  Widget _buildSummaryGrid(double totalRevenue, int totalBookings, double adminTotal, double ownerTotal) {
    final cards = [
      _metric('Total Booking Revenue', _inr(totalRevenue), Icons.payments_rounded, const Color(0xFF0F4C43), const Color(0xFFE8F5F2)),
      _metric('Total Bookings', '$totalBookings', Icons.receipt_long_rounded, const Color(0xFF2563EB), const Color(0xFFEFF6FF)),
      _metric('My Total Earnings', _inr(adminTotal), Icons.account_balance_rounded, const Color(0xFF7C3AED), const Color(0xFFF5F3FF)),
      _metric("Resort Owner's Earnings", _inr(ownerTotal), Icons.storefront_rounded, const Color(0xFFD97706), const Color(0xFFFFFBEB)),
    ];
    return LayoutBuilder(builder: (context, c) {
      final cross = c.maxWidth >= 1000 ? 4 : 2;
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: cards.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cross,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          mainAxisExtent: c.maxWidth >= 1000 ? 152 : 158,
        ),
        itemBuilder: (_, i) => cards[i],
      );
    });
  }

  Widget _metric(String title, String value, IconData icon, Color color, Color bg) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.08)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(padding: const EdgeInsets.all(7), decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: color, size: 18)),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF1E2D27))),
          ),
          const SizedBox(height: 2),
          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _buildCommissionSettings() {
    const previewAmount = 5000.0;
    // Razorpay fee: 2% of booking amount (standard domestic rate)
    const razorpayFeeRate = 0.02;
    // GST on Razorpay fee: 18%
    const gstOnRazorpayRate = 0.18;
    // Platform fee (TDR): included in razorpay fee above
    final razorpayFee = previewAmount * razorpayFeeRate;
    final gstOnRazorpay = razorpayFee * gstOnRazorpayRate;
    final totalRazorpayDeduction = razorpayFee + gstOnRazorpay;
    final netAfterRazorpay = previewAmount - totalRazorpayDeduction;
    final adminAmt = (netAfterRazorpay * _adminPercent / 100);
    final ownerAmt = netAfterRazorpay - adminAmt;
    return _card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionTitle(Icons.tune_rounded, 'Commission Settings'),
        const SizedBox(height: 6),
        Text('Set how each successful booking is split. Total must equal 100%.', style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade600)),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(
            child: _percentField('Admin Commission (%)', _adminPercentController, (v) {
              final val = double.tryParse(v);
              setState(() {
                if (val != null && val >= 0 && val <= 100) {
                  _adminPercent = val;
                  _ownerPercent = 100 - val;
                }
              });
            }),
          ),
          const SizedBox(width: 14),
          Expanded(child: _readonlyPercent('Resort Owner Share (%)', _ownerPercent)),
        ]),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 10,
            child: Row(children: [
              Expanded(flex: (_adminPercent.clamp(0, 100) * 10).round().clamp(1, 999), child: Container(color: const Color(0xFF0F4C43))),
              Expanded(flex: (_ownerPercent.clamp(0, 100) * 10).round().clamp(1, 999), child: Container(color: const Color(0xFFE5A93C))),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          _legendDot(const Color(0xFF0F4C43), 'Admin ${_adminPercent.toStringAsFixed(1)}%'),
          const SizedBox(width: 16),
          _legendDot(const Color(0xFFE5A93C), 'Owner ${_ownerPercent.toStringAsFixed(1)}%'),
        ]),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFFF7FAF8), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFDCEBE6))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Settlement Breakdown (₹5,000 booking)', style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 13, color: const Color(0xFF1E2D27))),
            const SizedBox(height: 10),
            _exampleRow('Gross Booking Amount', _inr(previewAmount)),
            const Divider(height: 16),
            Text('Razorpay Deductions', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.grey.shade500)),
            const SizedBox(height: 6),
            _exampleRow('  TDR / Processing Fee (2%)', '- ${_inr(razorpayFee)}', valueColor: Colors.red.shade400),
            _exampleRow('  GST on Razorpay Fee (18%)', '- ${_inr(gstOnRazorpay)}', valueColor: Colors.red.shade400),
            _exampleRow('  Total Razorpay Deduction', '- ${_inr(totalRazorpayDeduction)}', valueColor: Colors.red.shade600),
            const Divider(height: 16),
            _exampleRow('Net Settleable Amount', _inr(netAfterRazorpay), valueColor: const Color(0xFF0F4C43)),
            const Divider(height: 16),
            Text('Revenue Split', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.grey.shade500)),
            const SizedBox(height: 6),
            _exampleRow('  Admin Commission (${_adminPercent.toStringAsFixed(1)}%)', _inr(adminAmt), valueColor: const Color(0xFF0F4C43)),
            _exampleRow('  Resort Owner Share (${_ownerPercent.toStringAsFixed(1)}%)', _inr(ownerAmt), valueColor: const Color(0xFFB7791F)),
          ]),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _savingSettings ? null : _saveSettings,
            icon: _savingSettings
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.save_rounded, size: 18),
            label: Text(_savingSettings ? 'Saving...' : 'Save Commission Settings'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F4C43),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _percentField(String label, TextEditingController controller, ValueChanged<String> onChanged) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF334155))),
      const SizedBox(height: 6),
      TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: onChanged,
        decoration: InputDecoration(
          suffixText: '%',
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: Colors.grey.shade300)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: Colors.grey.shade300)),
        ),
      ),
    ]);
  }

  Widget _readonlyPercent(String label, double value) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF334155))),
      const SizedBox(height: 6),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.grey.shade300)),
        child: Text('${value.toStringAsFixed(value % 1 == 0 ? 0 : 2)} %', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700, color: const Color(0xFF1E2D27))),
      ),
    ]);
  }

  Widget _buildEarningsOverview(double adminTotal, double ownerTotal, double pendingOwner, double completedSettlements, double totalRevenue) {
    final maxVal = [adminTotal, ownerTotal, pendingOwner, completedSettlements, 1.0].reduce((a, b) => a > b ? a : b);
    return _card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionTitle(Icons.pie_chart_rounded, 'Earnings Overview'),
        const SizedBox(height: 6),
        Text('Real-time overview based on booking payment status.', style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade600)),
        const SizedBox(height: 16),
        _overviewRow('Total Admin Earnings', adminTotal, maxVal, const Color(0xFF0F4C43)),
        _overviewRow('Total Owner Earnings', ownerTotal, maxVal, const Color(0xFFE5A93C)),
        _overviewRow('Pending Owner Payments', pendingOwner, maxVal, const Color(0xFFF59E0B)),
        _overviewRow('Completed Settlements', completedSettlements, maxVal, const Color(0xFF10B981)),
        const SizedBox(height: 14),
        const Divider(),
        const SizedBox(height: 10),
        _miniStat('Revenue Distribution', totalRevenue <= 0 ? 'No completed revenue yet' : 'Admin ${_inr(adminTotal)}  •  Owner ${_inr(ownerTotal)}'),
        const SizedBox(height: 8),
        _miniStat('Settlement Status', '${_inr(pendingOwner)} pending • ${_inr(completedSettlements)} settled'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFFFFBEB), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFFDE68A))),
          child: Row(children: [
            const Icon(Icons.info_outline, color: Color(0xFFB45309), size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text('Earnings are counted only for successful (Completed) payments. Cancelled/Failed bookings are excluded.', style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF92400E)))),
          ]),
        ),
      ]),
    );
  }

  Widget _overviewRow(String label, double value, double maxVal, Color color) {
    final pct = maxVal <= 0 ? 0.0 : (value / maxVal).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF334155))),
          Text(_inr(value), style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF1E2D27))),
        ]),
        const SizedBox(height: 6),
        ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: pct, minHeight: 8, backgroundColor: Colors.grey.shade200, valueColor: AlwaysStoppedAnimation<Color>(color))),
      ]),
    );
  }

  Widget _buildTransactionsCard() {
    return _card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: _sectionTitle(Icons.receipt_rounded, 'Transaction History')),
          Text('${_transactions.length} records', style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 180,
            child: DropdownButtonFormField<String>(
              initialValue: _statusFilter,
              decoration: _inputDecoration('Payment Status'),
              items: const ['All', 'Completed', 'Pending', 'Failed'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              onChanged: (v) async {
                setState(() => _statusFilter = v ?? 'All');
                await _fetchTransactions();
                if (mounted) setState(() {});
              },
            ),
          ),
          _dateFilterButton(label: _fromDate == null ? 'From Date' : _fmtDate(_fromDate!), onTap: () => _pickDate(from: true)),
          _dateFilterButton(label: _toDate == null ? 'To Date' : _fmtDate(_toDate!), onTap: () => _pickDate(from: false)),
          TextButton.icon(
            onPressed: () async {
              setState(() {
                _fromDate = null;
                _toDate = null;
                _statusFilter = 'All';
              });
              await _fetchTransactions();
              if (mounted) setState(() {});
            },
            icon: const Icon(Icons.clear, size: 16),
            label: const Text('Clear Filters'),
          ),
        ]),
        const SizedBox(height: 14),
        if (_transactions.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              Icon(Icons.inbox_outlined, size: 40, color: Colors.grey.shade400),
              const SizedBox(height: 8),
              Text('No transactions found', style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: Colors.grey.shade700)),
              const SizedBox(height: 4),
              Text('Transactions appear automatically when bookings are confirmed/completed.', style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade500), textAlign: TextAlign.center),
            ]),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(const Color(0xFFF7F9F8)),
              columnSpacing: 18,
              dataRowMinHeight: 52,
              dataRowMaxHeight: 72,
              columns: const [
                DataColumn(label: Text('Booking ID')),
                DataColumn(label: Text('Customer')),
                DataColumn(label: Text('Resort')),
                DataColumn(label: Text('Total Amount')),
                DataColumn(label: Text('Admin Commission')),
                DataColumn(label: Text('Owner Share')),
                DataColumn(label: Text('Booking Date')),
                DataColumn(label: Text('Payment Status')),
                DataColumn(label: Text('Settlement')),
                DataColumn(label: Text('Action')),
              ],
              rows: _transactions.map((tx) {
                final paymentStatus = (tx['paymentStatus'] ?? '').toString();
                final settlement = (tx['settlementStatus'] ?? '').toString();
                final canSettle = paymentStatus == 'Completed' && settlement != 'Completed';
                return DataRow(cells: [
                  DataCell(Text('#${tx['bookingId'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w600))),
                  DataCell(Text((tx['customerName'] ?? '-').toString())),
                  DataCell(Text((tx['resortName'] ?? '-').toString())),
                  DataCell(Text(_inr(_num(tx['totalBookingAmount'])))),
                  DataCell(Text(_inr(_num(tx['adminCommissionAmount'])), style: const TextStyle(color: Color(0xFF0F4C43), fontWeight: FontWeight.w600))),
                  DataCell(Text(_inr(_num(tx['ownerShareAmount'])), style: const TextStyle(color: Color(0xFFB7791F), fontWeight: FontWeight.w600))),
                  DataCell(Text((tx['bookingDate'] ?? '-').toString())),
                  DataCell(_statusChip(paymentStatus)),
                  DataCell(_settlementChip(settlement)),
                  DataCell(canSettle
                      ? TextButton(onPressed: () => _markSettlement(tx, 'Completed'), child: const Text('Mark Settled', style: TextStyle(fontSize: 12)))
                      : Text(paymentStatus == 'Completed' ? 'Settled' : '-', style: TextStyle(color: Colors.grey.shade500, fontSize: 12))),
                ]);
              }).toList(),
            ),
          ),
      ]),
    );
  }

  Widget _statusChip(String status) {
    Color bg;
    Color fg;
    switch (status) {
      case 'Completed':
        bg = const Color(0xFFE8F5E9);
        fg = const Color(0xFF2E7D32);
        break;
      case 'Pending':
        bg = const Color(0xFFFFF8E1);
        fg = const Color(0xFFF57F17);
        break;
      case 'Failed':
        bg = const Color(0xFFFFEBEE);
        fg = const Color(0xFFC62828);
        break;
      default:
        bg = Colors.grey.shade100;
        fg = Colors.grey.shade700;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(status.isEmpty ? '-' : status, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
    );
  }

  Widget _settlementChip(String status) {
    final done = status == 'Completed';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: done ? const Color(0xFFE0F2F1) : const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(20)),
      child: Text(status.isEmpty ? 'Pending' : status, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: done ? const Color(0xFF0F766E) : const Color(0xFF475569))),
    );
  }

  Widget _dateFilterButton({required String label, required VoidCallback onTap}) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.calendar_today_outlined, size: 16),
      label: Text(label),
      style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF334155), side: BorderSide(color: Colors.grey.shade300), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14)),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: Colors.grey.shade300)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: Colors.grey.shade300)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
  }

  Widget _sectionTitle(IconData icon, String title) {
    return Row(children: [
      Icon(icon, size: 20, color: const Color(0xFF0F4C43)),
      const SizedBox(width: 8),
      Text(title, style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: const Color(0xFF1E2D27))),
    ]);
  }

  Widget _exampleRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label, style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade700)),
        Text(value, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: valueColor ?? const Color(0xFF1E2D27))),
      ]),
    );
  }

  Widget _miniStat(String label, String value) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 140, child: Text(label, style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500))),
      Expanded(child: Text(value, style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF1E2D27), fontWeight: FontWeight.w600))),
    ]);
  }

  Widget _legendDot(Color color, String text) {
    return Row(children: [
      Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
      const SizedBox(width: 6),
      Text(text, style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade700, fontWeight: FontWeight.w500)),
    ]);
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.08)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: child,
    );
  }
}
