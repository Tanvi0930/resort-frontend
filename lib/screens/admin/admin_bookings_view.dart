import 'package:flutter/material.dart';

class AdminBookingsView extends StatefulWidget {
  final List<Map<String, dynamic>> bookings;
  final List<Map<String, dynamic>> users;
  final List<Map<String, dynamic>> locations;
  final ValueChanged<Map<String, dynamic>> onBookingAdded;
  final Function(int, Map<String, dynamic>) onBookingUpdated;
  final ValueChanged<int> onBookingDeleted;

  const AdminBookingsView({
    super.key,
    required this.bookings,
    required this.users,
    required this.locations,
    required this.onBookingAdded,
    required this.onBookingUpdated,
    required this.onBookingDeleted,
  });

  @override
  State<AdminBookingsView> createState() => _AdminBookingsViewState();
}

class _AdminBookingsViewState extends State<AdminBookingsView> {
  String _searchQuery = '';
  String _selectedStatusFilter = 'All';
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> get _filteredBookings {
    var list = widget.bookings;

    if (_selectedStatusFilter != 'All') {
      list = list.where((b) => b['status'] == _selectedStatusFilter).toList();
    }

    if (_searchQuery.isNotEmpty) {
      list = list.where((b) {
        final guest = (b['guestName'] ?? '').toString().toLowerCase();
        final resort = (b['resortName'] ?? '').toString().toLowerCase();
        final query = _searchQuery.toLowerCase();
        return guest.contains(query) || resort.contains(query);
      }).toList();
    }

    return list;
  }

  void _showBookingFormDialog({int? index, Map<String, dynamic>? booking, bool offlineMode = false}) {
    final isEditing = index != null && booking != null;
    final normalUsers = widget.users.where((u) {
      final role = (u['role'] ?? '1').toString();
      return role == '1' || role.toLowerCase() == 'user';
    }).toList();
    final guestOptions = normalUsers.isNotEmpty ? normalUsers : widget.users;

    String? selectedGuest = isEditing
        ? (booking['guestName'] ?? '').toString()
        : (guestOptions.isNotEmpty ? (guestOptions[0]['name'] ?? '').toString() : null);
    final guestNameController = TextEditingController(text: selectedGuest ?? '');
    String? selectedResort = isEditing
        ? (booking['resortName'] ?? '').toString()
        : (widget.locations.isNotEmpty ? (widget.locations[0]['name'] ?? '').toString() : null);

    final dateController = TextEditingController(text: isEditing ? (booking['date'] ?? '').toString() : _formattedToday());
    final initialResortObj = widget.locations.firstWhere(
      (loc) => loc['name'] == selectedResort,
      orElse: () => <String, dynamic>{},
    );
    double adultPrice = ((initialResortObj['adultPrice'] as num?)?.toDouble() ?? (initialResortObj['price'] as num?)?.toDouble() ?? 699.0);
    double childPrice = ((initialResortObj['childPrice'] as num?)?.toDouble() ?? (adultPrice * 0.6).roundToDouble());

    int adultCount = isEditing ? ((booking['peopleCount'] as num?)?.toInt() ?? 1) : 1;
    int childCount = 0;
    int roomCount = isEditing ? ((booking['roomsCount'] as num?)?.toInt() ?? 0) : 0;
    int lockerCount = isEditing ? ((booking['lockersCount'] as num?)?.toInt() ?? 0) : 0;
    int costumeCount = 0;
    int foodComboCount = 0;
    int parkingCount = 0;
    int vipEntryCount = 0;
    bool buffet = isEditing ? ((booking['serviceOptions'] ?? '').toString().contains('Buffet')) : false;
    bool shuttle = isEditing ? ((booking['serviceOptions'] ?? '').toString().contains('Shuttle')) : false;

    final amountController = TextEditingController(text: isEditing ? (booking['amount'] ?? 0).toString() : '');
    String selectedStatus = isEditing ? (booking['status'] ?? 'Confirmed').toString() : 'Confirmed';
    String selectedBookingType = isEditing ? (booking['bookingType'] ?? 'Online').toString() : (offlineMode ? 'Offline' : 'Offline');
    bool autoAmount = !isEditing;

    double calcAmount() {
      final tickets = (adultCount * adultPrice) + (childCount * childPrice);
      final extras = (lockerCount * 150) + (costumeCount * 100) + (foodComboCount * 250) + (parkingCount * 50) + (vipEntryCount * 300) + (buffet ? 25 : 0) + (shuttle ? 30 : 0);
      final subtotal = tickets + extras;
      final gst = subtotal * 0.18;
      return subtotal + gst;
    }

    void refreshAmount(StateSetter setDialogState) {
      if (autoAmount) {
        amountController.text = calcAmount().toStringAsFixed(2);
      }
      setDialogState(() {});
    }

    if (autoAmount) amountController.text = calcAmount().toStringAsFixed(2);

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Widget counter(String label, String sub, int value, VoidCallback onMinus, VoidCallback onPlus) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(sub, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                  ])),
                  IconButton(onPressed: onMinus, icon: const Icon(Icons.remove_circle_outline)),
                  Text('$value', style: const TextStyle(fontWeight: FontWeight.bold)),
                  IconButton(onPressed: onPlus, icon: const Icon(Icons.add_circle_outline)),
                ]),
              );
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Text(isEditing ? 'Update Booking Details' : (offlineMode ? 'Create Offline Booking' : 'Create Booking'), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E2D27))),
              content: SizedBox(
                width: 560,
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (guestOptions.isNotEmpty)
                      DropdownButtonFormField<String>(
                        value: guestOptions.any((u) => (u['name'] ?? '').toString() == selectedGuest) ? selectedGuest : null,
                        decoration: const InputDecoration(labelText: 'Guest / Normal User', prefixIcon: Icon(Icons.person_outline)),
                        hint: const Text('Select normal user'),
                        items: guestOptions.map((u) => (u['name'] ?? '').toString()).where((name) => name.trim().isNotEmpty).toSet().map((name) => DropdownMenuItem(value: name, child: Text(name))).toList(),
                        onChanged: (val) { if (val != null) setDialogState(() { selectedGuest = val; guestNameController.text = val; }); },
                      )
                    else
                      TextField(controller: guestNameController, decoration: const InputDecoration(labelText: 'Guest / Normal User Name', prefixIcon: Icon(Icons.person_outline)), onChanged: (val) => selectedGuest = val),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedResort,
                      decoration: const InputDecoration(labelText: 'Resort / Location', prefixIcon: Icon(Icons.business_outlined)),
                      items: widget.locations.isNotEmpty
                          ? widget.locations.map((l) => (l['name'] ?? '').toString()).toSet().map((name) => DropdownMenuItem(value: name, child: Text(name))).toList()
                          : [DropdownMenuItem(value: selectedResort, child: Text(selectedResort ?? 'Default Resort'))],
                      onChanged: (val) {
                        if (val != null) {
                          selectedResort = val;
                          final resortObj = widget.locations.firstWhere((loc) => loc['name'] == val, orElse: () => <String, dynamic>{});
                          adultPrice = ((resortObj['adultPrice'] as num?)?.toDouble() ?? (resortObj['price'] as num?)?.toDouble() ?? 699.0);
                          childPrice = ((resortObj['childPrice'] as num?)?.toDouble() ?? (adultPrice * 0.6).roundToDouble());
                          refreshAmount(setDialogState);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: dateController,
                      decoration: const InputDecoration(labelText: 'Visit Date', prefixIcon: Icon(Icons.calendar_today_outlined)),
                      onTap: () async {
                        FocusScope.of(context).requestFocus(FocusNode());
                        final picked = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2025), lastDate: DateTime(2028));
                        if (picked != null) {
                          final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
                          dateController.text = picked.day.toString() + ' ' + months[picked.month - 1] + ' ' + picked.year.toString();
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    const Align(alignment: Alignment.centerLeft, child: Text('Guests & Facilities', style: TextStyle(fontWeight: FontWeight.bold))),
                    counter('Adults', 'Rs ' + adultPrice.toStringAsFixed(0) + ' each', adultCount, () { if (adultCount > 1) { adultCount--; refreshAmount(setDialogState); } }, () { adultCount++; refreshAmount(setDialogState); }),
                    counter('Children (4-12)', 'Rs ' + childPrice.toStringAsFixed(0) + ' each', childCount, () { if (childCount > 0) { childCount--; refreshAmount(setDialogState); } }, () { childCount++; refreshAmount(setDialogState); }),
                    counter('Deluxe Rooms', 'Included / room count', roomCount, () { if (roomCount > 0) { roomCount--; refreshAmount(setDialogState); } }, () { roomCount++; refreshAmount(setDialogState); }),
                    counter('Digital Lockers', 'Rs 150 per locker', lockerCount, () { if (lockerCount > 0) { lockerCount--; refreshAmount(setDialogState); } }, () { lockerCount++; refreshAmount(setDialogState); }),
                    const Divider(),
                    const Align(alignment: Alignment.centerLeft, child: Text('Add-ons', style: TextStyle(fontWeight: FontWeight.bold))),
                    counter('Swimwear Costume', 'Rs 100 / set', costumeCount, () { if (costumeCount > 0) { costumeCount--; refreshAmount(setDialogState); } }, () { costumeCount++; refreshAmount(setDialogState); }),
                    counter('Food Combo Meal', 'Rs 250 / meal', foodComboCount, () { if (foodComboCount > 0) { foodComboCount--; refreshAmount(setDialogState); } }, () { foodComboCount++; refreshAmount(setDialogState); }),
                    counter('Vehicle Parking', 'Rs 50 / vehicle', parkingCount, () { if (parkingCount > 0) { parkingCount--; refreshAmount(setDialogState); } }, () { parkingCount++; refreshAmount(setDialogState); }),
                    counter('VIP Express Pass', 'Rs 300 / person', vipEntryCount, () { if (vipEntryCount > 0) { vipEntryCount--; refreshAmount(setDialogState); } }, () { vipEntryCount++; refreshAmount(setDialogState); }),
                    CheckboxListTile(contentPadding: EdgeInsets.zero, title: const Text('Veg & Non-Veg Lunch Buffet (+Rs 25)'), value: buffet, onChanged: (v) { buffet = v ?? false; refreshAmount(setDialogState); }),
                    CheckboxListTile(contentPadding: EdgeInsets.zero, title: const Text('Airport Shuttle Pickup (+Rs 30)'), value: shuttle, onChanged: (v) { shuttle = v ?? false; refreshAmount(setDialogState); }),
                    const SizedBox(height: 8),
                    TextField(
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Total Amount (Rs)',
                        prefixIcon: const Icon(Icons.currency_rupee_outlined),
                        helperText: autoAmount ? 'Auto-calculated (incl. 18% GST)' : 'Manual amount',
                        suffixIcon: IconButton(icon: Icon(autoAmount ? Icons.calculate : Icons.edit), onPressed: () { autoAmount = !autoAmount; refreshAmount(setDialogState); }),
                      ),
                      onChanged: (_) { autoAmount = false; },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedBookingType,
                      decoration: const InputDecoration(labelText: 'Booking Type', prefixIcon: Icon(Icons.storefront_outlined)),
                      items: ['Offline', 'Online'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                      onChanged: (val) { if (val != null) setDialogState(() => selectedBookingType = val); },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedStatus,
                      decoration: const InputDecoration(labelText: 'Booking Status', prefixIcon: Icon(Icons.info_outline)),
                      items: ['Confirmed', 'Pending', 'Cancelled', 'Completed'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                      onChanged: (val) { if (val != null) setDialogState(() => selectedStatus = val); },
                    ),
                  ]),
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
                ElevatedButton(
                  onPressed: () {
                    final date = dateController.text.trim();
                    final amountText = amountController.text.trim();
                    final guestName = (guestOptions.isNotEmpty ? (selectedGuest ?? '') : guestNameController.text).trim();
                    if (guestName.isEmpty || selectedResort == null || date.isEmpty || amountText.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please fill out all fields')));
                      return;
                    }
                    final amount = double.tryParse(amountText) ?? 0.0;
                    final List<String> services = [];
                    if (lockerCount > 0) services.add('Locker (x' + lockerCount.toString() + ')');
                    if (costumeCount > 0) services.add('Costume (x' + costumeCount.toString() + ')');
                    if (foodComboCount > 0) services.add('Food Combo (x' + foodComboCount.toString() + ')');
                    if (parkingCount > 0) services.add('Parking (x' + parkingCount.toString() + ')');
                    if (vipEntryCount > 0) services.add('VIP Entry (x' + vipEntryCount.toString() + ')');
                    if (buffet) services.add('Buffet');
                    if (shuttle) services.add('Shuttle');
                    final data = {
                      'id': isEditing ? booking['id'] : 'B' + (widget.bookings.length + 342).toString(),
                      'resortName': selectedResort,
                      'guestName': guestName,
                      'date': date,
                      'status': selectedStatus,
                      'amount': amount,
                      'bookingType': selectedBookingType,
                      'peopleCount': adultCount + childCount,
                      'roomsCount': roomCount,
                      'lockersCount': lockerCount,
                      'serviceOptions': services.isEmpty ? 'Standard Entry' : services.join(', '),
                      'category': 'Water Park',
                    };
                    if (isEditing) {
                      final originalIndex = widget.bookings.indexOf(booking);
                      widget.onBookingUpdated(originalIndex, data);
                    } else {
                      widget.onBookingAdded(data);
                    }
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F4C43), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                  child: Text(isEditing ? 'Save Changes' : 'Create Booking', style: const TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDeleteConfirmDialog(Map<String, dynamic> booking) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Booking Record', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to delete the booking for guest ${booking['guestName']} at ${booking['resortName']}? This removes the log permanently.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              final originalIndex = widget.bookings.indexOf(booking);
              widget.onBookingDeleted(originalIndex);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Remove Record', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showForceCancelDialog(Map<String, dynamic> booking) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Force Cancellation & Refund Gateway', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
        content: Text('WARNING: You are about to initiate an administrative force cancellation for guest ${booking['guestName']}. This will immediately trigger the Stripe/Refund API workflow and mark this booking cancelled.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Back', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              final originalIndex = widget.bookings.indexOf(booking);
              final updated = Map<String, dynamic>.from(booking);
              updated['status'] = 'Cancelled';
              widget.onBookingUpdated(originalIndex, updated);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Booking administrative force cancel complete. Refund queue registered.')),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Force Cancel Booking', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showDisputeResolveDialog(Map<String, dynamic> booking) {
    showDialog(
      context: context,
      builder: (context) {
        String resolutionNote = 'Guest claimed booking details incorrect';
        return AlertDialog(
          title: const Text('Resolve Booking Dispute', style: TextStyle(fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Dispute details for Guest ${booking['guestName']}. Claim Value: ₹${booking['amount']}'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: 'Full Refund to Wallet',
                decoration: const InputDecoration(labelText: 'Dispute Resolution Option'),
                items: ['Full Refund to Wallet', 'Owner Payout Retained', 'Split 50/50 Refund'].map((opt) {
                  return DropdownMenuItem(value: opt, child: Text(opt));
                }).toList(),
                onChanged: (val) {},
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Dismiss'),
            ),
            ElevatedButton(
              onPressed: () {
                final originalIndex = widget.bookings.indexOf(booking);
                final updated = Map<String, dynamic>.from(booking);
                updated['status'] = 'Cancelled';
                widget.onBookingUpdated(originalIndex, updated);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Dispute resolved. Status updated and payout adjustments processed.')),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F4C43)),
              child: const Text('Apply Resolution'),
            ),
          ],
        );
      },
    );
  }

  void _showScanQrDialog() {
    final qrController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: const [
            Icon(Icons.qr_code_scanner_rounded, color: Color(0xFF0F9D94)),
            SizedBox(width: 8),
            Text('Scan / Verify Ticket', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter or scan the Ticket Reference ID (e.g. AQ-849102 or guest name):',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: qrController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Ticket ID (e.g. AQ-849102)',
                prefixIcon: const Icon(Icons.qr_code_2_rounded, color: Color(0xFF0F9D94)),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton.icon(
            onPressed: () {
              final query = qrController.text.trim();
              if (query.isEmpty) return;
              Navigator.pop(ctx);
              _verifyTicketEntry(query);
            },
            icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
            label: const Text('Verify Entry', style: TextStyle(fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F9D94),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  void _verifyTicketEntry(String ticketIdQuery) {
    int matchedIndex = -1;
    Map<String, dynamic>? matchedBooking;

    for (int i = 0; i < widget.bookings.length; i++) {
      final b = widget.bookings[i];
      final idStr = (b['id'] ?? b['bookingId'] ?? '').toString();
      final guest = (b['guestName'] ?? '').toString();
      if (idStr.contains(ticketIdQuery) || ticketIdQuery.contains(idStr) || guest.toLowerCase().contains(ticketIdQuery.toLowerCase())) {
        matchedIndex = i;
        matchedBooking = b;
        break;
      }
    }

    if (matchedBooking == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ticket "$ticketIdQuery" not found or invalid.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final updated = Map<String, dynamic>.from(matchedBooking);
    updated['status'] = 'Entry Successful';
    widget.onBookingUpdated(matchedIndex, updated);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Entry Verified!', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.verified_user_rounded, color: Color(0xFF15803D), size: 48),
            const SizedBox(height: 12),
            Text('Guest: ${updated['guestName']}', style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('Resort: ${updated['resortName']}'),
            Text('Date: ${updated['date']}'),
            Text('Visitors: ${updated['peopleCount'] ?? 1} Guests'),
            const SizedBox(height: 12),
            const Text('Status updated to "Entry Successful". Access Granted!', style: TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF15803D)),
            child: const Text('Grant Entry', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  String _formattedToday() {
    final now = DateTime.now();
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${now.day} ${months[now.month - 1]} ${now.year}';
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 800;
    final confirmed = widget.bookings.where((b) => b['status'] == 'Confirmed').length;
    final pending = widget.bookings.where((b) => b['status'] == 'Pending').length;

    return Column(
      children: [
        // Top action buttons
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _showBookingFormDialog(),
                  icon: const Icon(Icons.add, size: 16, color: Colors.white),
                  label: const Text('Add Booking', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F4C43),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _showScanQrDialog,
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 16, color: Colors.white),
                  label: const Text('Scan QR Ticket', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F4C43),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    elevation: 0,
                  ),
                ),
              ),
            ],
          ),
        ),
        // Search bar
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Container(
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F5F7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: const InputDecoration(
                hintText: 'Search guest or resort...',
                hintStyle: TextStyle(fontSize: 13, color: Colors.grey),
                prefixIcon: Icon(Icons.search, size: 18, color: Colors.grey),
                suffixIcon: Icon(Icons.arrow_forward, size: 16, color: Colors.grey),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ),
        // Filter chips
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip('All', widget.bookings.length),
                const SizedBox(width: 8),
                _filterChip('Confirmed', confirmed),
                const SizedBox(width: 8),
                _filterChip('Pending', pending),
              ],
            ),
          ),
        ),
        // List
        Expanded(
          child: _filteredBookings.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.calendar_today_outlined, size: 56, color: Colors.grey.shade300),
                      const SizedBox(height: 12),
                      const Text('No bookings found.', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                )
              : isDesktop
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: _buildBookingsTable(),
                    )
                  : _buildBookingsCardList(),
        ),
      ],
    );
  }

  Widget _filterChip(String label, int count) {
    final isSelected = _selectedStatusFilter == label;
    return GestureDetector(
      onTap: () => setState(() => _selectedStatusFilter = label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0F4C43) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF0F4C43) : Colors.grey.shade300,
          ),
        ),
        child: Text(
          '$label $count',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : Colors.black87,
          ),
        ),
      ),
    );
  }

  Widget _buildBookingsTable() {
    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SizedBox(
        width: double.infinity,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(const Color(0xFFF7F9F6)),
          horizontalMargin: 12,
          columnSpacing: 20,
          columns: const [
            DataColumn(label: Text('Booking ID', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Guest Name', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Resort', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Check-In', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Amount', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Type', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
          ],
          rows: _filteredBookings.map((b) {
            final status = b['status'];
            Color statusColor = Colors.grey;

            if (status == 'Confirmed') statusColor = const Color(0xFF0F4C43);
            else if (status == 'Pending') statusColor = const Color(0xFFE5A93C);
            else if (status == 'Cancelled') statusColor = const Color(0xFFE57373);
            else if (status == 'Completed') statusColor = const Color(0xFF5A93E5);

            final priceString = "₹${((b['amount'] is num ? (b['amount'] as num) : num.tryParse(b['amount']?.toString() ?? '0') ?? 0).toInt()).toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}";

            final bookingType = (b['bookingType'] ?? 'Online').toString();
            final isOffline = bookingType.toLowerCase() == 'offline';
            return DataRow(
              cells: [
                DataCell(Text(b['id'])),
                DataCell(Text(b['guestName'])),
                DataCell(Text(b['resortName'])),
                DataCell(Text(b['date'])),
                DataCell(Text(priceString, style: const TextStyle(fontWeight: FontWeight.bold))),
                DataCell(Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isOffline ? const Color(0xFFE3F2FD) : const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(bookingType, style: TextStyle(color: isOffline ? const Color(0xFF1565C0) : const Color(0xFF2E7D32), fontWeight: FontWeight.bold, fontSize: 11)),
                )),
                DataCell(Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: statusColor.withOpacity(0.12), borderRadius: BorderRadius.circular(6)),
                  child: Text(status, style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11)),
                )),
                DataCell(Row(
                  children: [
                    if (status != 'Cancelled') ...[
                      IconButton(
                        icon: const Icon(Icons.cancel_presentation, size: 18, color: Colors.redAccent),
                        onPressed: () => _showForceCancelDialog(b),
                        tooltip: 'Force Cancel Booking',
                      ),
                      IconButton(
                        icon: const Icon(Icons.handshake_outlined, size: 18, color: Colors.orangeAccent),
                        onPressed: () => _showDisputeResolveDialog(b),
                        tooltip: 'Resolve Dispute',
                      ),
                    ],
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.grey),
                      onPressed: () => _showBookingFormDialog(index: widget.bookings.indexOf(b), booking: b),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                      onPressed: () => _showDeleteConfirmDialog(b),
                    ),
                  ],
                )),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildBookingsCardList() {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: _filteredBookings.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final b = _filteredBookings[index];
        final status = (b['status'] ?? 'Pending').toString();
        final bookingType = (b['bookingType'] ?? 'Online').toString();
        final rawAmount = b['amount'];
        final amount = rawAmount is num ? rawAmount.toDouble() : double.tryParse(rawAmount?.toString() ?? '0') ?? 0.0;
        final resortName = (b['resortName'] ?? '').toString();
        final guestName = (b['guestName'] ?? '').toString();
        final date = (b['date'] ?? '').toString();
        final serial = '#${(index + 1).toString().padLeft(3, '0')}'
            ' ${bookingType}';

        Color statusBg;
        Color statusColor;
        if (status == 'Confirmed') {
          statusBg = const Color(0xFFDCFCE7);
          statusColor = const Color(0xFF15803D);
        } else if (status == 'Pending') {
          statusBg = const Color(0xFFFEF9C3);
          statusColor = const Color(0xFFB45309);
        } else if (status == 'Cancelled') {
          statusBg = const Color(0xFFFFE4E6);
          statusColor = const Color(0xFFBE123C);
        } else {
          statusBg = const Color(0xFFE0F2FE);
          statusColor = const Color(0xFF0369A1);
        }

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE8EDF2)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Row 1: serial + status
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      serial,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                // Guest name
                Text(
                  guestName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 10),
                // Resort + Date row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Resort', style: TextStyle(fontSize: 10, color: Colors.grey)),
                          const SizedBox(height: 2),
                          Text(
                            resortName,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F4C43)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Date', style: TextStyle(fontSize: 10, color: Colors.grey)),
                          const SizedBox(height: 2),
                          Text(
                            date,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                const SizedBox(height: 10),
                // Cost + Actions row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Cost', style: TextStyle(fontSize: 10, color: Colors.grey)),
                        const SizedBox(height: 2),
                        Text(
                          '₹${amount.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        // Cancel
                        if (status != 'Cancelled')
                          _actionBtn(
                            icon: Icons.close,
                            bg: const Color(0xFFFFE4E6),
                            iconColor: const Color(0xFFBE123C),
                            onTap: () => _showForceCancelDialog(b),
                          ),
                        if (status != 'Cancelled') const SizedBox(width: 8),
                        // QR / Dispute
                        _actionBtn(
                          icon: Icons.handshake_outlined,
                          bg: const Color(0xFFFEF3C7),
                          iconColor: const Color(0xFFB45309),
                          onTap: () => _showDisputeResolveDialog(b),
                        ),
                        const SizedBox(width: 8),
                        // Edit
                        _actionBtn(
                          icon: Icons.edit_outlined,
                          bg: const Color(0xFFF1F5F9),
                          iconColor: const Color(0xFF475569),
                          onTap: () => _showBookingFormDialog(
                            index: widget.bookings.indexOf(b),
                            booking: b,
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Delete
                        _actionBtn(
                          icon: Icons.delete_outline,
                          bg: const Color(0xFFFFE4E6),
                          iconColor: const Color(0xFFBE123C),
                          onTap: () => _showDeleteConfirmDialog(b),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _actionBtn({required IconData icon, required Color bg, required Color iconColor, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, size: 16, color: iconColor),
      ),
    );
  }
}
