import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../api_configue.dart';
import 'admin_dashboard_view.dart';
import 'admin_users_view.dart';
import 'admin_locations_view.dart';
import 'admin_bookings_view.dart';
import '../owner/owner_resort_details_view.dart';
import '../login_screen.dart';
import 'admin_extra_modules_views.dart';
import 'admin_money_split_view.dart';

class AdminPanelScreen extends StatefulWidget {
  final String? adminName;
  final String? adminRole;

  const AdminPanelScreen({
    super.key,
    this.adminName,
    this.adminRole,
  });

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  int _selectedMenuIndex = 0;

  // Live Database States
  List<Map<String, dynamic>> _resorts = [];
  List<Map<String, dynamic>> _locations = [];
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _activities = [];
  List<String> _dbStates = []; // Default states from database

  // Dynamic SharedPreferences-backed States
  List<Map<String, dynamic>> _owners = [];
  List<Map<String, dynamic>> _verifications = [];
  List<Map<String, dynamic>> _coupons = [];
  List<Map<String, dynamic>> _banners = [];
  List<Map<String, dynamic>> _tickets = [];
  List<Map<String, dynamic>> _auditLogs = [];
  List<Map<String, dynamic>> _faqs = [];
  List<Map<String, dynamic>> _notificationsOutbox = [];
  String _termsPolicy = '1. Standard check-in time is 12:00 PM. Check-out is 11:00 AM.\n2. Guests must present valid identification documents upon arrival.';
  String _privacyPolicy = 'We respect privacy principles. Contact information is securely kept and never shared.';
  
  Map<String, dynamic> _systemSettings = {
    'commissionRate': 12.5,
    'taxRate': 5.0,
    'maintenanceMode': false,
    'instantBooking': true,
    'smsOtpLogin': true,
    'refundWindowHours': 48.0
  };

  @override
  void initState() {
    super.initState();
    _loadLocalData();
    _fetchUsersFromBackend();
    _fetchLocationsFromBackend();
    _fetchStatesFromBackend();
    _fetchBookingsFromBackend();
    _fetchResortsFromBackend();
  }

  // --- SharedPreferences Storage Helpers ---
  Future<void> _loadLocalData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _verifications = _decodeList(prefs.getString('admin_verifications'));
      _coupons = _decodeList(prefs.getString('admin_coupons'));
      _banners = _decodeList(prefs.getString('admin_banners'));
      _tickets = _decodeList(prefs.getString('admin_tickets'));
      _auditLogs = _decodeList(prefs.getString('admin_audit_logs'));
      _faqs = _decodeList(prefs.getString('admin_faqs'));
      _notificationsOutbox = _decodeList(prefs.getString('admin_notifications_outbox'));
      _termsPolicy = prefs.getString('admin_terms_policy') ?? _termsPolicy;
      _privacyPolicy = prefs.getString('admin_privacy_policy') ?? _privacyPolicy;

      final settingsStr = prefs.getString('admin_settings');
      if (settingsStr != null) {
        _systemSettings = jsonDecode(settingsStr);
      }
    });
  }

  List<Map<String, dynamic>> _decodeList(String? jsonStr) {
    if (jsonStr == null) return [];
    try {
      final List<dynamic> decoded = jsonDecode(jsonStr);
      return decoded.map((item) => Map<String, dynamic>.from(item)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> _saveLocalList(String key, List<Map<String, dynamic>> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(list));
  }

  // --- Backend Sync Functions ---
  Future<void> _fetchResortsFromBackend() async {
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final response = await http.get(Uri.parse('$baseUrl/api/resorts'));
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        setState(() {
          _resorts = data.map((item) {
            return {
              'id': (item['id'] ?? '').toString(),
              'name': item['name'] ?? '',
              'location': item['location'] ?? '',
              'contactNo': item['contactNo'] ?? '',
              'email': item['email'] ?? '',
              'rooms': item['rooms'] ?? 0,
              'lockerNo': item['lockerNo'] ?? 0,
              'price': item['price'] ?? 0.0,
              'adultPrice': item['adultPrice'] ?? item['price'] ?? 0.0,
              'childPrice': item['childPrice'],
              'serviceOption': item['serviceOption'] ?? '',
              'imageUrl': item['imageUrl'] ?? '',
              'videoUrl': item['videoUrl'] ?? '',
              'rating': item['rating'] ?? 4.5,
              'description': item['description'] ?? '',
              'category': item['category'] ?? '',
              'status': item['status'] ?? 'Approved',
              'veg': item['veg'] ?? false,
              'nonVeg': item['nonVeg'] ?? false,
              'breakfast': item['breakfast'] ?? false,
              'breaksnacks': item['breaksnacks'] ?? false,
              'foodDetails': {
                'veg': item['veg'] ?? false,
                'nonVeg': item['nonVeg'] ?? false,
                'breakfast': item['breakfast'] ?? false,
                'breaksnacks': item['breaksnacks'] ?? false,
              }
            };
          }).toList();
          _updateOwnersList();
        });
      }
    } catch (e) {
      debugPrint('Error fetching resorts: $e');
    }
  }

  Future<void> _fetchBookingsFromBackend() async {
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final response = await http.get(Uri.parse('$baseUrl/api/bookings'));
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        setState(() {
          _bookings = data.map((item) {
            return Map<String, dynamic>.from(item as Map).map(
              (k, v) => MapEntry(k.toString(), v),
            )..['bookingType'] ??= 'Online';
          }).toList();
        });
      }
    } catch (e) {
      debugPrint('Error fetching bookings: $e');
    }
  }

  Future<void> _fetchLocationsFromBackend() async {
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final response = await http.get(Uri.parse('$baseUrl/api/locations'));
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        setState(() {
          _locations = data.map((item) {
            return {
              'id': (item['id'] ?? '').toString(),
              'city': item['city'] ?? '',
              'state': item['state'] ?? '',
              'pin': item['pin'] ?? '',
            };
          }).toList();
        });
      }
    } catch (e) {
      debugPrint('Error fetching locations: $e');
    }
  }

  Future<void> _fetchStatesFromBackend() async {
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final response = await http.get(Uri.parse('$baseUrl/api/states'));
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        setState(() {
          _dbStates = data.map((item) => (item['name'] ?? '').toString()).toList();
        });
      }
    } catch (e) {
      debugPrint('Error fetching states: $e');
    }
  }

  Future<void> _fetchUsersFromBackend() async {
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final response = await http.get(Uri.parse('$baseUrl/api/auth/users'));
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        setState(() {
          _users = data.map((item) {
            return {
              'id': (item['id'] ?? '').toString(),
              'name': item['name'] ?? '',
              'email': item['email'] ?? '',
              'phone': item['emailOrPhone'] ?? '',
              'role': item['role'] ?? '1',
              'status': item['status'] ?? 'Active',
              'joinDate': item['joinDate'] ?? '25 Jul 2026',
            };
          }).toList();
          _updateOwnersList();
        });
      }
    } catch (e) {
      debugPrint('Error fetching users: $e');
    }
  }

  // Filter Owners from database Users where role == '3'
  void _updateOwnersList() {
    setState(() {
      _owners = _users.where((u) => u['role'] == '3').map((u) => {
        'id': u['id'],
        'name': u['name'],
        'emailOrPhone': u['phone'],
        'status': u['status'],
        'joinDate': u['joinDate'],
        'resortsCount': _resorts.where((r) => r['email'] == u['email']).length,
        'verified': u['status'] == 'Active',
      }).toList();
    });
  }

  // --- Audit Log Tracker Helper ---
  void _addAuditLog(String action) {
    setState(() {
      _auditLogs.insert(0, {
        'action': action,
        'adminName': widget.adminName ?? 'SuperAdmin',
        'ip': '127.0.0.1',
        'timestamp': DateTime.now().toLocal().toString().split('.')[0],
      });
      _saveLocalList('admin_audit_logs', _auditLogs);
    });
  }

  // --- Callback Event Handlers ---
  Future<void> _handleOwnerAction(String ownerId, String action, String value) async {
    // Find the user entry index that corresponds to the owner id
    final uIdx = _users.indexWhere((u) => u['id'] == ownerId);
    if (uIdx != -1) {
      final updatedUser = Map<String, dynamic>.from(_users[uIdx]);
      if (action == 'verify') {
        updatedUser['status'] = 'Active';
      } else if (action == 'suspend') {
        updatedUser['status'] = 'Suspended';
      } else if (action == 'activate') {
        updatedUser['status'] = 'Active';
      }
      await _handleUserUpdated(uIdx, updatedUser);
      _addAuditLog('$action action applied to Owner ID: $ownerId');
    }
  }

  void _handleVerificationStatus(int id, String status) {
    setState(() {
      final idx = _verifications.indexWhere((v) => v['id'] == id);
      if (idx != -1) {
        _verifications[idx]['status'] = status;
        _saveLocalList('admin_verifications', _verifications);
        _addAuditLog('Verification Case #$id marked as $status');
      }
    });
  }

  void _handleCouponAdded(Map<String, dynamic> coupon) {
    setState(() {
      _coupons.add(coupon);
      _saveLocalList('admin_coupons', _coupons);
      _addAuditLog('Created promotion coupon: ${coupon['code']}');
    });
  }

  void _handleCouponDelete(int id) {
    setState(() {
      _coupons.removeWhere((c) => c['id'] == id);
      _saveLocalList('admin_coupons', _coupons);
      _addAuditLog('Deleted promotion coupon ID: $id');
    });
  }

  void _handleBannerAdded(Map<String, dynamic> banner) {
    setState(() {
      _banners.add(banner);
      _saveLocalList('admin_banners', _banners);
      _addAuditLog('Uploaded marketing banner: ${banner['title']}');
    });
  }

  void _handleBannerDelete(int id) {
    setState(() {
      _banners.removeWhere((b) => b['id'] == id);
      _saveLocalList('admin_banners', _banners);
      _addAuditLog('Deleted banner campaign ID: $id');
    });
  }

  void _handleCommissionSave(double rate) {
    setState(() {
      _systemSettings['commissionRate'] = rate;
      SharedPreferences.getInstance().then((prefs) {
        prefs.setString('admin_settings', jsonEncode(_systemSettings));
      });
      _addAuditLog('Commission Rate set to $rate%');
    });
  }

  void _handleRefundResult(int refundId, bool approve) {
    setState(() {
      _addAuditLog('Refund decision on Case #$refundId: ${approve ? "Approved" : "Denied"}');
    });
  }

  void _handleSendReply(int ticketId, String text) {
    setState(() {
      final idx = _tickets.indexWhere((t) => t['id'] == ticketId);
      if (idx != -1) {
        _tickets[idx]['replies'].add({'sender': 'Admin', 'text': text, 'date': 'Just Now'});
        _saveLocalList('admin_tickets', _tickets);
        _addAuditLog('Responded to Support ticket #$ticketId');
      }
    });
  }

  void _handleSaveSettings(Map<String, dynamic> settings) {
    setState(() {
      _systemSettings = settings;
      SharedPreferences.getInstance().then((prefs) {
        prefs.setString('admin_settings', jsonEncode(_systemSettings));
      });
      _addAuditLog('System Configuration settings updated.');
    });
  }

  void _handleFaqAdded(String q, String a) {
    setState(() {
      _faqs.add({'q': q, 'a': a});
      _saveLocalList('admin_faqs', _faqs);
      _addAuditLog('Added FAQ Question: $q');
    });
  }

  void _handleSavePolicies(String terms, String privacy) {
    setState(() {
      _termsPolicy = terms;
      _privacyPolicy = privacy;
      SharedPreferences.getInstance().then((prefs) {
        prefs.setString('admin_terms_policy', terms);
        prefs.setString('admin_privacy_policy', privacy);
      });
      _addAuditLog('CMS policies terms/privacy document updated.');
    });
  }

  void _handleSendNotification(String title, String body, String audience) {
    setState(() {
      _notificationsOutbox.insert(0, {
        'title': title,
        'body': body,
        'audience': audience,
        'date': DateTime.now().toLocal().toString().split(' ')[0],
      });
      _saveLocalList('admin_notifications_outbox', _notificationsOutbox);
      _addAuditLog('Broadcast announcement pushed to audience: $audience');
    });
  }

  // --- CRUD State Callbacks ---
  Future<void> _handleResortAdded(Map<String, dynamic> resort) async {
    _addAuditLog('New resort added: ${resort['name']}');
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      setState(() {
        _resorts.add(resort);
      });
      final response = await http.post(
        Uri.parse('$baseUrl/api/resorts'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': resort['name'],
          'location': resort['location'],
          'contactNo': resort['contactNo'],
          'email': resort['email'],
          'rooms': resort['rooms'],
          'lockerNo': resort['lockerNo'],
          'price': resort['price'],
          'adultPrice': resort['adultPrice'] ?? resort['price'],
          'childPrice': resort['childPrice'],
          'serviceOption': resort['serviceOption'],
          'imageUrl': resort['imageUrl'],
          'videoUrl': resort['videoUrl'],
          'rating': resort['rating'],
          'description': resort['description'],
          'veg': resort['foodDetails']?['veg'] ?? resort['veg'] ?? false,
          'nonVeg': resort['foodDetails']?['nonVeg'] ?? resort['nonVeg'] ?? false,
          'breakfast': resort['foodDetails']?['breakfast'] ?? resort['breakfast'] ?? false,
          'breaksnacks': resort['foodDetails']?['breaksnacks'] ?? resort['breaksnacks'] ?? false,
          'category': resort['category'],
        }),
      );
      if (response.statusCode == 201) {
        _fetchResortsFromBackend();
      }
    } catch (e) {
      debugPrint('Error adding resort: $e');
    }
  }

  Future<void> _handleResortUpdated(int index, Map<String, dynamic> resort) async {
    _addAuditLog('Resort details updated: ${resort['name']}');
    if (index >= 0 && index < _resorts.length) {
      setState(() {
        _resorts[index] = resort;
      });
    }
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final response = await http.put(
        Uri.parse('$baseUrl/api/resorts/${resort['id']}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': resort['name'],
          'location': resort['location'],
          'contactNo': resort['contactNo'],
          'email': resort['email'],
          'rooms': resort['rooms'],
          'lockerNo': resort['lockerNo'],
          'price': resort['price'],
          'adultPrice': resort['adultPrice'] ?? resort['price'],
          'childPrice': resort['childPrice'],
          'serviceOption': resort['serviceOption'],
          'imageUrl': resort['imageUrl'],
          'videoUrl': resort['videoUrl'],
          'rating': resort['rating'],
          'description': resort['description'],
          'veg': resort['foodDetails']?['veg'] ?? resort['veg'] ?? false,
          'nonVeg': resort['foodDetails']?['nonVeg'] ?? resort['nonVeg'] ?? false,
          'breakfast': resort['foodDetails']?['breakfast'] ?? resort['breakfast'] ?? false,
          'breaksnacks': resort['foodDetails']?['breaksnacks'] ?? resort['breaksnacks'] ?? false,
          'category': resort['category'],
        }),
      );
      if (response.statusCode == 200) {
        _fetchResortsFromBackend();
      }
    } catch (e) {
      debugPrint('Error updating resort: $e');
    }
  }

  Future<void> _handleResortDeleted(int index) async {
    final rs = _resorts[index];
    _addAuditLog('Resort deleted: ${rs['name']}');
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final response = await http.delete(
        Uri.parse('$baseUrl/api/resorts/${rs['id']}'),
      );
      if (response.statusCode == 200) {
        _fetchResortsFromBackend();
      }
    } catch (e) {
      debugPrint('Error deleting resort: $e');
    }
  }

  Future<void> _handleUserAdded(Map<String, dynamic> user) async {
    _addAuditLog('New user account registered: ${user['name']}');
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final payload = {
        'emailOrPhone': user['phone'],
        'password': 'Password123',
        'name': user['name'],
        'email': user['email'],
        'role': user['role'] ?? '1',
        'status': user['status'] ?? 'Active',
        'joinDate': user['joinDate'],
      };
      debugPrint('[AddUser] Sending payload: ${jsonEncode(payload)}');
      final response = await http.post(
        Uri.parse('$baseUrl/api/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );
      debugPrint('[AddUser] Response: ${response.statusCode} ${response.body}');
      if (response.statusCode == 201) {
        _fetchUsersFromBackend();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('User created successfully'), backgroundColor: Colors.green),
          );
        }
      } else {
        final msg = jsonDecode(response.body)['message'] ?? 'Failed to create user';
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $msg'), backgroundColor: Colors.redAccent),
          );
        }
      }
    } catch (e) {
      debugPrint('Error adding user: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Network error: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _handleUserUpdated(int index, Map<String, dynamic> user) async {
    _addAuditLog('User status/details updated: ${user['name']}');
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final response = await http.put(
        Uri.parse('$baseUrl/api/auth/profile/edit'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'userId': user['id'],
          'name': user['name'],
          'email': user['email'],
          'role': user['role'],
          'status': user['status'],
        }),
      );
      if (response.statusCode == 200) {
        _fetchUsersFromBackend();
      }
    } catch (e) {
      debugPrint('Error updating user: $e');
    }
  }

  Future<void> _handleUserDeleted(int index) async {
    final user = _users[index];
    _addAuditLog('User deleted: ${user['name']}');
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final response = await http.delete(
        Uri.parse('$baseUrl/api/auth/users/${user['id']}'),
      );
      if (response.statusCode == 200) {
        _fetchUsersFromBackend();
      }
    } catch (e) {
      debugPrint('Error deleting user: $e');
    }
  }

  Future<void> _handleLocationAdded(Map<String, dynamic> loc) async {
    _addAuditLog('New city location added: ${loc['city']}');
    setState(() {
      _locations.add(loc);
    });
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final response = await http.post(
        Uri.parse('$baseUrl/api/locations'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'city': loc['city'],
          'state': loc['state'],
          'pin': loc['pin'],
        }),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        _fetchLocationsFromBackend();
      }
    } catch (e) {
      debugPrint('Error adding location: $e');
    }
  }

  Future<void> _handleLocationUpdated(int index, Map<String, dynamic> loc) async {
    _addAuditLog('Location coordinates modified: ${loc['city']}');
    if (index >= 0 && index < _locations.length) {
      setState(() {
        _locations[index] = loc;
      });
    }
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final rawId = (loc['id'] ?? '').toString().replaceAll(RegExp(r'[^0-9]'), '');
      if (rawId.isNotEmpty) {
        final response = await http.put(
          Uri.parse('$baseUrl/api/locations/$rawId'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'city': loc['city'],
            'state': loc['state'],
            'pin': loc['pin'],
          }),
        );
        if (response.statusCode == 200 || response.statusCode == 201) {
          _fetchLocationsFromBackend();
        }
      }
    } catch (e) {
      debugPrint('Error updating location: $e');
    }
  }

  Future<void> _handleLocationDeleted(int index) async {
    if (index < 0 || index >= _locations.length) return;
    final loc = _locations[index];
    _addAuditLog('Location city deleted: ${loc['city']}');
    setState(() {
      _locations.removeAt(index);
    });
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final locId = (loc['id'] ?? '').toString();
      final rawId = locId.replaceAll(RegExp(r'[^0-9]'), '');
      final targetId = rawId.isNotEmpty ? rawId : locId;
      if (targetId.isNotEmpty) {
        final response = await http.delete(
          Uri.parse('$baseUrl/api/locations/$targetId'),
        );
        debugPrint('Delete location response code: ${response.statusCode}');
        if (response.statusCode == 200 || response.statusCode == 204) {
          _fetchLocationsFromBackend();
        }
      }
    } catch (e) {
      debugPrint('Error deleting location: $e');
    }
  }

  Future<void> _handleBookingAdded(Map<String, dynamic> bk) async {
    _addAuditLog('Manual booking created for ${bk['guestName']}');
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final response = await http.post(
        Uri.parse('$baseUrl/api/bookings'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'resortName': bk['resortName'],
          'guestName': bk['guestName'],
          'date': bk['date'],
          'status': bk['status'],
          'amount': bk['amount'],
          'bookingType': bk['bookingType'] ?? 'Offline',
          'peopleCount': bk['peopleCount'],
          'roomsCount': bk['roomsCount'],
          'lockersCount': bk['lockersCount'],
          'serviceOptions': bk['serviceOptions'],
          'category': bk['category'],
        }),
      );
      if (response.statusCode == 201) {
        _fetchBookingsFromBackend();
      }
    } catch (e) {
      debugPrint('Error adding booking: $e');
    }
  }

  Future<void> _handleBookingUpdated(int index, Map<String, dynamic> bk) async {
    _addAuditLog('Booking details modified: Guest ${bk['guestName']}');
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final response = await http.put(
        Uri.parse('$baseUrl/api/bookings/${bk['id']}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'resortName': bk['resortName'],
          'guestName': bk['guestName'],
          'date': bk['date'],
          'status': bk['status'],
          'amount': bk['amount'],
          'bookingType': bk['bookingType'] ?? 'Online',
          'peopleCount': bk['peopleCount'],
          'roomsCount': bk['roomsCount'],
          'lockersCount': bk['lockersCount'],
          'serviceOptions': bk['serviceOptions'],
          'category': bk['category'],
        }),
      );
      if (response.statusCode == 200) {
        _fetchBookingsFromBackend();
      }
    } catch (e) {
      debugPrint('Error updating booking: $e');
    }
  }

  Future<void> _handleBookingDeleted(int index) async {
    final bk = _bookings[index];
    _addAuditLog('Booking removed: Guest ${bk['guestName']}');
    try {
      final baseUrl = ApiConfigue.baseUrl.replaceAll(' ', '');
      final response = await http.delete(
        Uri.parse('$baseUrl/api/bookings/${bk['id']}'),
      );
      if (response.statusCode == 200) {
        _fetchBookingsFromBackend();
      }
    } catch (e) {
      debugPrint('Error deleting booking: $e');
    }
  }

  // --- Router mapper to Subviews ---
  Widget _buildSelectedView() {
    switch (_selectedMenuIndex) {
      case 0:
        return AdminDashboardView(
          resorts: _resorts,
          locations: _locations,
          users: _users,
          bookings: _bookings,
          activities: _activities,
          onNavigate: (index) {
            setState(() {
              _selectedMenuIndex = index;
            });
          },
        );
      case 1:
        return OwnerResortDetailsView(
          resorts: _resorts,
          locations: _locations,
          isAdmin: true,
          onResortAdded: _handleResortAdded,
          onResortUpdated: _handleResortUpdated,
          onResortDeleted: _handleResortDeleted,
        );
      case 2:
        return AdminLocationsView(
          locations: _locations,
          defaultStates: _dbStates,
          onLocationAdded: _handleLocationAdded,
          onLocationUpdated: _handleLocationUpdated,
          onLocationDeleted: _handleLocationDeleted,
        );
      case 3:
        return AdminBookingsView(
          bookings: _bookings,
          users: _users,
          locations: _resorts,
          onBookingAdded: _handleBookingAdded,
          onBookingUpdated: _handleBookingUpdated,
          onBookingDeleted: _handleBookingDeleted,
        );
      case 4:
        return AdminUsersView(
          users: _users,
          bookings: _bookings,
          onUserAdded: _handleUserAdded,
          onUserUpdated: _handleUserUpdated,
          onUserDeleted: _handleUserDeleted,
        );
      case 5:
        return const AdminMoneySplitView();
      default:
        return AdminDashboardView(
          resorts: _resorts,
          users: _users,
          bookings: _bookings,
          activities: _activities,
          onNavigate: (index) {
            setState(() {
              _selectedMenuIndex = index;
            });
          },
        );
    }
  }

  String _getMenuTitle(int index) {
    const Map<int, String> titles = {
      0: 'Dashboard',
      1: 'Resort',
      2: 'Location',
      3: 'Booking',
      4: 'Guest',
      5: 'Merchant Settlement',
    };
    return titles[index] ?? 'Dashboard';
  }

  int _getBottomBarIndex(int selectedIndex) {
    if (selectedIndex >= 0 && selectedIndex <= 5) return selectedIndex;
    return 0;
  }

  void _onBottomBarItemTapped(int index) {
    setState(() {
      _selectedMenuIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 900;

    if (isDesktop) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: Row(
          children: [
            // Left Fixed Navigation Sidebar
            SizedBox(
              width: 260,
              child: _buildSidebarNavigation(),
            ),

            // Right Main Content Area
            Expanded(
              child: Column(
                children: [
                  _buildHeaderBar(context),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: KeyedSubtree(
                        key: ValueKey<int>(_selectedMenuIndex),
                        child: _buildSelectedView(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Mobile / Narrow view
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      drawer: Drawer(
        child: _buildSidebarNavigation(),
      ),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: Text(
          _getMenuTitle(_selectedMenuIndex),
          style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: const Color(0xFF0F172A), fontSize: 16),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: Color(0xFFEF4444)),
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
              );
            },
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: KeyedSubtree(
          key: ValueKey<int>(_selectedMenuIndex),
          child: _buildSelectedView(),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.grey.withValues(alpha: 0.12))),
        ),
        child: BottomNavigationBar(
          currentIndex: _getBottomBarIndex(_selectedMenuIndex),
          onTap: _onBottomBarItemTapped,
          backgroundColor: Colors.white,
          elevation: 0,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: const Color(0xFF4F46E5),
          unselectedItemColor: const Color(0xFF94A3B8),
          selectedLabelStyle: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 11),
          unselectedLabelStyle: GoogleFonts.inter(fontWeight: FontWeight.w500, fontSize: 11),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard),
              label: 'Dashboard',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.holiday_village_outlined),
              activeIcon: Icon(Icons.holiday_village),
              label: 'Resort',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.location_on_outlined),
              activeIcon: Icon(Icons.location_on),
              label: 'Location',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.book_online_outlined),
              activeIcon: Icon(Icons.book_online),
              label: 'Booking',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.people_outline),
              activeIcon: Icon(Icons.people),
              label: 'Guest',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.account_balance_wallet_outlined),
              activeIcon: Icon(Icons.account_balance_wallet),
              label: 'Settlement',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSidebarNavigation() {
    final navItems = [
      {'index': 0, 'label': 'Dashboard', 'icon': Icons.dashboard_rounded},
      {'index': 1, 'label': 'Resort', 'icon': Icons.holiday_village_rounded},
      {'index': 2, 'label': 'Location', 'icon': Icons.location_on_rounded},
      {'index': 3, 'label': 'Booking', 'icon': Icons.book_online_rounded},
      {'index': 4, 'label': 'Guest', 'icon': Icons.people_alt_rounded},
      {'index': 5, 'label': 'Merchant Settlement', 'icon': Icons.account_balance_wallet_rounded},
    ];

    return Container(
      color: const Color(0xFF0F172A),
      child: Column(
        children: [
          // Logo Branding
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF6366F1), Color(0xFF4F46E5)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF4F46E5).withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.holiday_village_rounded, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RESORT HUB',
                      style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 1.2,
                      ),
                    ),
                    Text(
                      'Admin Workspace',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Divider(color: Color(0xFF1E293B), height: 1),
          ),

          // Menu List
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              itemCount: navItems.length,
              itemBuilder: (context, i) {
                final item = navItems[i];
                final idx = item['index'] as int;
                final isSelected = _selectedMenuIndex == idx;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: isSelected ? const Color(0xFF4F46E5).withOpacity(0.15) : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: () {
                        setState(() => _selectedMenuIndex = idx);
                        if (Scaffold.maybeOf(context)?.isDrawerOpen ?? false) {
                          Navigator.pop(context);
                        }
                      },
                      hoverColor: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          border: isSelected 
                              ? const Border(left: BorderSide(color: Color(0xFF4F46E5), width: 3)) 
                              : null,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              item['icon'] as IconData,
                              size: 22,
                              color: isSelected ? const Color(0xFF818CF8) : const Color(0xFF64748B),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                item['label'] as String,
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                  color: isSelected ? Colors.white : const Color(0xFF94A3B8),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Bottom Admin Profile Box
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF334155), width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF4F46E5), width: 2),
                  ),
                  child: CircleAvatar(
                    backgroundColor: const Color(0xFF312E81),
                    radius: 20,
                    child: Text(
                      (widget.adminName ?? 'A')[0].toUpperCase(),
                      style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.adminName ?? 'System Admin',
                        style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Super Administrator',
                        style: GoogleFonts.inter(color: const Color(0xFF94A3B8), fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderBar(BuildContext context) {
    final showBackButton = _selectedMenuIndex != 0;

    return Container(
      height: 80,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border(
          bottom: BorderSide(
            color: Colors.grey.withOpacity(0.1),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          if (showBackButton) ...[
            Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
                onPressed: () {
                  setState(() {
                    _selectedMenuIndex = 0; // Go back to Dashboard home
                  });
                },
                tooltip: 'Back to Dashboard',
              ),
            ),
            const SizedBox(width: 16),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF2FF),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.dashboard_customize_rounded, color: Color(0xFF4F46E5), size: 24),
            ),
            const SizedBox(width: 16),
          ],

          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _getMenuTitle(_selectedMenuIndex),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E293B),
                  ),
                ),
                if (!showBackButton) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Overview & Statistics',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: const Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          
          // Search Bar
          Expanded(
            flex: 3,
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, color: Color(0xFF94A3B8), size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search resorts, bookings, guests...',
                        hintStyle: GoogleFonts.inter(color: const Color(0xFF94A3B8), fontSize: 14),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                      style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1E293B)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          const SizedBox(width: 24),
          
          // Notification Bell
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.notifications_outlined, size: 22, color: Color(0xFF64748B)),
                  onPressed: () {
                    setState(() => _selectedMenuIndex = 12);
                  },
                  tooltip: 'Notifications',
                ),
                Positioned(
                  top: 10,
                  right: 12,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          
          // Quick Settings
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.settings_outlined, size: 22, color: Color(0xFF64748B)),
              onPressed: () {},
            ),
          ),
          
          const SizedBox(width: 24),
          Container(height: 32, width: 1, color: const Color(0xFFE2E8F0)),
          const SizedBox(width: 24),

          // User Profile Dropdown
          InkWell(
            onTap: () {},
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: const Color(0xFFEEF2FF),
                    child: Text(
                      (widget.adminName ?? 'A')[0].toUpperCase(),
                      style: GoogleFonts.inter(color: const Color(0xFF4F46E5), fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.adminName ?? 'System Admin',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1E293B),
                        ),
                      ),
                      Text(
                        'Admin',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: const Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF64748B), size: 20),
                ],
              ),
            ),
          ),
          
          const SizedBox(width: 16),
          // Logout Container
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.logout_rounded, size: 20, color: Color(0xFFEF4444)),
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                );
              },
              tooltip: 'Logout',
            ),
          ),
        ],
      ),
    );
  }
}
