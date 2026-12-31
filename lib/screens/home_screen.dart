import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import '../api_configue.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../utils/favorites_manager.dart';
import '../widgets/resort_image_widget.dart';
import 'login_screen.dart';
import 'user_resort_details_screen.dart';

class _HomeTokens {
  static const Color primary = Color(0xFF005F57);
  static const Color primaryContainer = Color(0xFF0B7A70);
  static const Color primaryTint = Color(0xFFE7F3F0);
  static const Color onPrimaryTint = Color(0xFF003732);
  static const Color goldCta = Color(0xFFD0A45A);
  static const Color onGoldCta = Color(0xFF281900);
  static const Color starColor = Color(0xFF7B5815);
  static const Color error = Color(0xFFBA1A1A);
  static const Color errorTint = Color(0xFFFFDAD6);
  static const Color surface = Color(0xFFF7FAFA);
  static const Color surfaceLowest = Color(0xFFFFFFFF);
  static const Color surfaceLow = Color(0xFFF1F4F4);
  static const Color surfaceContainer = Color(0xFFEBEEEE);
  static const Color surfaceVariant = Color(0xFFD9E5E2);
  static const Color onSurface = Color(0xFF181C1D);
  static const Color onSurfaceVariant = Color(0xFF3E4947);
  static const Color outlineVariant = Color(0xFFBDC9C6);
  static const Color darkScrim = Color(0xFF101414);
}

class HomeScreen extends StatefulWidget {
  final String userName;
  final VoidCallback? onViewAll;
  final VoidCallback? onFavoritesChanged;

  const HomeScreen({
    super.key,
    this.userName = 'Guest',
    this.onViewAll,
    this.onFavoritesChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<dynamic> _locations = [];
  List<dynamic> _allResorts = [];
  List<dynamic> _filteredResorts = [];

  List<String> _states = [];
  List<String> _cities = [];

  String? _selectedState;
  String? _selectedCity;

  String _searchQuery = '';

  bool _isLoading = true;
  bool _locationPopupShown = false;
  UserLocation? _detectedLocation;
  List<String> _wishlistedResorts = [];

  static const String _fallbackHeroImage =
      'https://images.unsplash.com/photo-1540541338287-41700207dee6?q=80&w=2070';

  @override
  void initState() {
    super.initState();
    _fetchData();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    final favs = await FavoritesManager.getFavorites();
    if (!mounted) return;
    setState(() {
      _wishlistedResorts = favs;
    });
    widget.onFavoritesChanged?.call();
  }

  Future<void> _toggleFavorite(String name) async {
    final isFav = await FavoritesManager.toggleFavorite(name);
    if (!mounted) return;
    setState(() {
      if (isFav) {
        if (!_wishlistedResorts.contains(name)) _wishlistedResorts.add(name);
      } else {
        _wishlistedResorts.remove(name);
      }
    });
    widget.onFavoritesChanged?.call();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isFav ? 'Added to Wishlist' : 'Removed from Wishlist'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  Future<void> _handleLogout() async {
    await AuthService.clearSession();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  List<String> _citiesForState(List<dynamic> locs, String? state) {
    if (state == null || state.isEmpty) return [];
    final Set<String> citySet = {};
    for (final loc in locs) {
      if (loc['state'] != null && loc['city'] != null) {
        String locState = loc['state'].toString().trim().toLowerCase();
        locState = locState.isNotEmpty
            ? (locState[0].toUpperCase() + locState.substring(1))
            : '';
        if (locState == state) {
          String cityStr = loc['city'].toString().trim().toLowerCase();
          cityStr = cityStr.isNotEmpty
              ? (cityStr[0].toUpperCase() + cityStr.substring(1))
              : '';
          if (cityStr.isNotEmpty) citySet.add(cityStr);
        }
      }
    }
    return citySet.toList();
  }

  String? _matchLocationValue(List<String> options, String target) {
    final t = target.trim().toLowerCase();
    if (t.isEmpty) return null;
    for (final opt in options) {
      final o = opt.trim().toLowerCase();
      if (o == t || o.contains(t) || t.contains(o)) return opt;
    }
    return null;
  }

  void _onStateSelected(String? state) {
    if (state == null) return;
    final citiesList = _citiesForState(_locations, state);
    setState(() {
      _selectedState = state;
      _cities = citiesList;
      _selectedCity = citiesList.isNotEmpty ? citiesList.first : null;
      _applyFilters();
    });
  }

  void _onCitySelected(String? city) {
    if (city == null) return;
    setState(() {
      _selectedCity = city;
      _applyFilters();
    });
  }

  void _applyDetectedLocation(UserLocation loc) {
    final matchedState = _matchLocationValue(_states, loc.state);
    final targetState = matchedState ?? _selectedState;
    final citiesForTarget = _citiesForState(_locations, targetState);
    final matchedCity = _matchLocationValue(citiesForTarget, loc.city);

    setState(() {
      _detectedLocation = loc;
      if (matchedState != null) {
        _selectedState = matchedState;
        _cities = citiesForTarget;
        _selectedCity =
            matchedCity ?? (citiesForTarget.isNotEmpty ? citiesForTarget.first : null);
      }
      _applyFilters();
    });
  }

  Future<void> _showLocationAndPincodeDialog({String? initialMessage}) async {
    if (!mounted) return;
    final selected = await showDialog<UserLocation>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _LocationAndPincodeDialog(
        initialPincode: _detectedLocation?.pincode ?? '',
        initialMessage: initialMessage,
        backendLocations: _locations,
      ),
    );
    if (selected != null && mounted) {
      _applyDetectedLocation(selected);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Location set: ${selected.displayLabel}'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _fetchData() async {
    try {
      final locRes = await http.get(Uri.parse('${ApiConfigue.baseUrl}/api/locations'));
      final resRes = await http.get(Uri.parse('${ApiConfigue.baseUrl}/api/resorts'));

      List<dynamic> fetchedLocs = [];
      List<dynamic> fetchedResorts = [];

      if (locRes.statusCode == 200) {
        fetchedLocs = json.decode(locRes.body) as List<dynamic>;
      }
      if (resRes.statusCode == 200) {
        fetchedResorts = json.decode(resRes.body) as List<dynamic>;
      }

      final List<dynamic> mergedResorts = fetchedResorts
          .where((r) => r is Map && r['name'] != null)
          .toList();

      final Set<String> stateSet = {};
      for (final loc in fetchedLocs) {
        if (loc['state'] != null) {
          String stateStr = loc['state'].toString().trim().toLowerCase();
          if (stateStr.isNotEmpty) {
            stateStr = stateStr[0].toUpperCase() + stateStr.substring(1);
            stateSet.add(stateStr);
          }
        }
      }

      final List<String> statesList = stateSet.toList();
      final savedLoc = await LocationService.getSavedLocation();

      String? defaultState;
      if (savedLoc != null) {
        defaultState = _matchLocationValue(statesList, savedLoc.state);
      }
      defaultState ??= statesList.isNotEmpty ? statesList.first : null;

      final List<String> citiesList = _citiesForState(fetchedLocs, defaultState);
      String? defaultCity;
      if (savedLoc != null) {
        defaultCity = _matchLocationValue(citiesList, savedLoc.city);
      }
      defaultCity ??= citiesList.isNotEmpty ? citiesList.first : null;

      if (!mounted) return;
      setState(() {
        _locations = fetchedLocs;
        _allResorts = mergedResorts;
        _states = statesList;
        _cities = citiesList;
        _detectedLocation = savedLoc;
        _selectedState = defaultState;
        _selectedCity = defaultCity;
        _isLoading = false;
        _applyFilters();
      });

      // Show popup only until the user sets live location OR enters a pincode once.
      if (!_locationPopupShown && savedLoc == null) {
        final setupDone = await LocationService.hasCompletedLocationSetup();
        final liveActive =
            setupDone ? true : await LocationService.isLiveLocationActive();
        if (!setupDone && !liveActive && mounted) {
          _locationPopupShown = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _showLocationAndPincodeDialog();
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (!mounted) return;
      setState(() {
        _allResorts = [];
        _states = [];
        _cities = [];
        _selectedState = null;
        _selectedCity = null;
        _isLoading = false;
        _applyFilters();
      });
    }
  }

  void _applyFilters() {
    List<dynamic> temp = List.from(_allResorts);

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      temp = temp.where((r) {
        final name = r['name']?.toString().toLowerCase() ?? '';
        final loc = r['location']?.toString().toLowerCase() ?? '';
        final cat = r['category']?.toString().toLowerCase() ?? '';
        return name.contains(q) || loc.contains(q) || cat.contains(q);
      }).toList();
    }

    if (_selectedState != null && _selectedState!.isNotEmpty) {
      final st = _selectedState!.toLowerCase();
      temp = temp.where((r) {
        final loc = r['location']?.toString().toLowerCase() ?? '';
        return loc.contains(st);
      }).toList();
    }

    if (_selectedCity != null && _selectedCity!.isNotEmpty) {
      final ct = _selectedCity!.toLowerCase();
      temp = temp.where((r) {
        final loc = r['location']?.toString().toLowerCase() ?? '';
        return loc.contains(ct);
      }).toList();
    }

    setState(() {
      _filteredResorts = temp;
    });
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Good Morning';
    if (hour >= 12 && hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String _formatPrice(dynamic rawPrice) {
    final value = rawPrice is num
        ? rawPrice.round()
        : (double.tryParse(rawPrice?.toString() ?? '')?.round() ?? 0);
    return value.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]},',
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _HomeTokens.surface,
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: _HomeTokens.primary),
            )
          : Column(
              children: [
                // Sticky App Header
                _buildStickyHeader(),

                // Scrollable Main Content
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      await _fetchData();
                      await _loadFavorites();
                    },
                    color: _HomeTokens.primary,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHeroBanner(),
                          const SizedBox(height: 16),
                          _buildLocationAndSearchCard(),
                          const SizedBox(height: 22),
                          _buildPopularResortsSection(),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildStickyHeader() {
    final initial = widget.userName.trim().isNotEmpty
        ? widget.userName.trim()[0].toUpperCase()
        : 'G';

    return Container(
      decoration: BoxDecoration(
        color: _HomeTokens.surfaceLowest,
        border: Border(
          bottom: BorderSide(
            color: _HomeTokens.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // Avatar
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: _HomeTokens.primary,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: GoogleFonts.redHatDisplay(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Greeting & User Name
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _getGreeting(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.commissioner(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _HomeTokens.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      widget.userName.trim().isNotEmpty
                          ? widget.userName.trim()
                          : 'Guest',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.redHatDisplay(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: _HomeTokens.onSurface,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Notifications Button
              Stack(
                children: [
                  Material(
                    color: _HomeTokens.surfaceLowest,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: () => _showNotificationsSheet(context),
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: _HomeTokens.outlineVariant),
                        ),
                        child: const Icon(
                          Icons.notifications_none_rounded,
                          size: 20,
                          color: _HomeTokens.onSurface,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: _HomeTokens.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              // Logout Button
              Material(
                color: _HomeTokens.surfaceLowest,
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: _handleLogout,
                  customBorder: const CircleBorder(),
                  hoverColor: _HomeTokens.errorTint.withValues(alpha: 0.4),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: _HomeTokens.outlineVariant),
                    ),
                    child: const Icon(
                      Icons.logout_rounded,
                      size: 19,
                      color: _HomeTokens.error,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroBanner() {
    return Container(
      height: 196,
      width: double.infinity,
      decoration: BoxDecoration(
        color: _HomeTokens.primaryContainer,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            _fallbackHeroImage,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              color: _HomeTokens.primaryContainer,
            ),
          ),
          // Dark legible gradient overlay matching design
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  _HomeTokens.darkScrim.withValues(alpha: 0.92),
                  _HomeTokens.darkScrim.withValues(alpha: 0.72),
                  _HomeTokens.darkScrim.withValues(alpha: 0.56),
                ],
              ),
            ),
          ),
          // Banner content (single card, no resort name)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BOOK DIRECT WITH VERIFIED RESORT OWNERS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.commissioner(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.8,
                        color: Colors.white.withValues(alpha: 0.92),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Featured Water Parks & Resorts',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.redHatDisplay(
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ElevatedButton(
                      onPressed: () {
                        if (widget.onViewAll != null) {
                          widget.onViewAll!();
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _HomeTokens.goldCta,
                        foregroundColor: _HomeTokens.onGoldCta,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        'Book Now',
                        style: GoogleFonts.commissioner(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Zero middleman fees',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.commissioner(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.92),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationAndSearchCard() {
    final locationLabel = _detectedLocation != null &&
            _detectedLocation!.pincode.isNotEmpty
        ? _detectedLocation!.displayLabel
        : (_selectedCity != null && _selectedState != null
            ? '$_selectedCity, $_selectedState'
            : (_selectedState ??
                (_detectedLocation != null
                    ? _detectedLocation!.displayLabel
                    : 'Select Location')));

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _HomeTokens.surfaceLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _HomeTokens.outlineVariant.withValues(alpha: 0.6),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Top row: location label + Nearest pill
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 18,
                color: _HomeTokens.primary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: InkWell(
                  onTap: () => _showLocationAndPincodeDialog(),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      locationLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.commissioner(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: _HomeTokens.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: _HomeTokens.primaryTint,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  onTap: () => _showLocationAndPincodeDialog(),
                  borderRadius: BorderRadius.circular(999),
                  hoverColor: _HomeTokens.surfaceVariant,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _HomeTokens.outlineVariant),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.my_location_rounded,
                          size: 15,
                          color: _HomeTokens.onPrimaryTint,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Nearest',
                          style: GoogleFonts.commissioner(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _HomeTokens.onPrimaryTint,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Middle row: search input + teal filter button
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 42,
                  decoration: BoxDecoration(
                    color: _HomeTokens.surfaceLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _HomeTokens.outlineVariant),
                  ),
                  child: TextField(
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val;
                        _applyFilters();
                      });
                    },
                    style: GoogleFonts.commissioner(
                      fontSize: 13,
                      color: _HomeTokens.onSurface,
                    ),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: _HomeTokens.onSurfaceVariant,
                      ),
                      hintText: 'Search resorts, water parks...',
                      hintStyle: GoogleFonts.commissioner(
                        fontSize: 13,
                        color: _HomeTokens.onSurfaceVariant,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: _HomeTokens.primary,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () => _showLocationPickerBottomSheet(context),
                  borderRadius: BorderRadius.circular(12),
                  hoverColor: _HomeTokens.primaryContainer,
                  child: const SizedBox(
                    width: 42,
                    height: 42,
                    child: Icon(
                      Icons.tune_rounded,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Bottom row: State & City dropdowns
          Row(
            children: [
              Expanded(
                child: _buildCompactDropdown(
                  hint: 'State',
                  value: _selectedState,
                  items: _states,
                  onChanged: _onStateSelected,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildCompactDropdown(
                  hint: 'City',
                  value: _selectedCity,
                  items: _cities,
                  onChanged: _onCitySelected,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompactDropdown({
    required String hint,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    final safeValue = (value != null && items.contains(value)) ? value : null;
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: _HomeTokens.surfaceLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _HomeTokens.outlineVariant),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: safeValue,
          hint: Text(
            hint,
            style: GoogleFonts.commissioner(
              fontSize: 13,
              color: _HomeTokens.onSurfaceVariant,
            ),
          ),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: _HomeTokens.onSurfaceVariant,
          ),
          items: items.map((item) {
            return DropdownMenuItem<String>(
              value: item,
              child: Text(
                item,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.commissioner(
                  fontSize: 13,
                  color: _HomeTokens.onSurface,
                ),
              ),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildPopularResortsSection() {
    final list = _filteredResorts;
    final locationLabel = _selectedCity ?? _selectedState ?? 'You';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Popular Near $locationLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.redHatDisplay(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _HomeTokens.onSurface,
                    ),
                  ),
                  Text(
                    '${list.length} verified resort${list.length == 1 ? '' : 's'} found',
                    style: GoogleFonts.commissioner(
                      fontSize: 13,
                      color: _HomeTokens.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: widget.onViewAll,
              style: TextButton.styleFrom(
                foregroundColor: _HomeTokens.primary,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'View All',
                    style: GoogleFonts.commissioner(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.chevron_right_rounded, size: 18),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (list.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
            decoration: BoxDecoration(
              color: _HomeTokens.surfaceLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _HomeTokens.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.location_off_outlined,
                  size: 42,
                  color: _HomeTokens.outlineVariant,
                ),
                const SizedBox(height: 10),
                Text(
                  'No resorts found in $locationLabel',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.redHatDisplay(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _HomeTokens.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Try selecting a different state, city, or pincode.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.commissioner(
                    fontSize: 13,
                    color: _HomeTokens.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 14),
            itemBuilder: (context, index) {
              final raw = list[index];
              final resort = raw is Map<String, dynamic>
                  ? raw
                  : Map<String, dynamic>.from(raw as Map);
              return _buildResortCard(resort);
            },
          ),
      ],
    );
  }

  Widget _buildResortCard(Map<String, dynamic> resort) {
    final name = (resort['name'] ?? 'Resort').toString();
    final location = (resort['location'] ?? '').toString();
    final category = (resort['category'] ?? '').toString().trim();
    final rooms = resort['rooms'];
    final rating = (resort['rating'] is num)
        ? (resort['rating'] as num).toDouble()
        : (double.tryParse(resort['rating']?.toString() ?? '') ?? 0.0);
    final price = resort['adultPrice'] ?? resort['price'] ?? 0;
    final isFav = _wishlistedResorts.contains(name);

    final subtitleParts = <String>[];
    if (location.isNotEmpty) subtitleParts.add(location);
    if (category.isNotEmpty) {
      subtitleParts.add(category);
    } else if (rooms is num && rooms > 0) {
      subtitleParts.add('${rooms.toInt()} rooms');
    }
    final subtitleText = subtitleParts.join(' • ');

    return Material(
      color: _HomeTokens.surfaceLowest,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => UserResortDetailsScreen(resortData: resort),
            ),
          ).then((_) => _loadFavorites());
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _HomeTokens.outlineVariant.withValues(alpha: 0.6),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Card image
              SizedBox(
                height: 176,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ResortImageWidget(
                      resort: resort,
                      height: 176,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: Container(
                        color: _HomeTokens.surfaceContainer,
                        child: const Center(
                          child: Icon(
                            Icons.villa_outlined,
                            size: 42,
                            color: _HomeTokens.primary,
                          ),
                        ),
                      ),
                    ),
                    // Top-left Verified pill
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _HomeTokens.surfaceLowest.withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Verified',
                          style: GoogleFonts.commissioner(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _HomeTokens.primary,
                          ),
                        ),
                      ),
                    ),
                    // Top-right Wishlist toggle
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Material(
                        color: _HomeTokens.surfaceLowest.withValues(alpha: 0.92),
                        shape: const CircleBorder(),
                        child: InkWell(
                          onTap: () => _toggleFavorite(name),
                          customBorder: const CircleBorder(),
                          child: SizedBox(
                            width: 34,
                            height: 34,
                            child: Icon(
                              isFav
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 18,
                              color: isFav
                                  ? _HomeTokens.error
                                  : _HomeTokens.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Card details
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.redHatDisplay(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: _HomeTokens.onSurface,
                                ),
                              ),
                              if (subtitleText.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  subtitleText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.commissioner(
                                    fontSize: 13,
                                    color: _HomeTokens.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 17,
                              color: _HomeTokens.starColor,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              rating > 0 ? rating.toStringAsFixed(1) : 'New',
                              style: GoogleFonts.commissioner(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _HomeTokens.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(
                      height: 1,
                      color: _HomeTokens.outlineVariant.withValues(alpha: 0.45),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: RichText(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text: '₹${_formatPrice(price)}',
                                  style: GoogleFonts.commissioner(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: _HomeTokens.primary,
                                  ),
                                ),
                                TextSpan(
                                  text: ' / person',
                                  style: GoogleFonts.commissioner(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                    color: _HomeTokens.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Book Direct',
                          style: GoogleFonts.commissioner(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _HomeTokens.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLocationPickerBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _HomeTokens.surfaceLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _HomeTokens.outlineVariant,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Select Destination Location',
                    style: GoogleFonts.redHatDisplay(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _HomeTokens.onSurface,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'State',
                    style: GoogleFonts.commissioner(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _HomeTokens.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _buildCompactDropdown(
                    hint: 'Select State',
                    value: _selectedState,
                    items: _states,
                    onChanged: (val) {
                      _onStateSelected(val);
                      setModalState(() {});
                    },
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'City',
                    style: GoogleFonts.commissioner(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _HomeTokens.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _buildCompactDropdown(
                    hint: 'Select City',
                    value: _selectedCity,
                    items: _cities,
                    onChanged: (val) {
                      _onCitySelected(val);
                      setModalState(() {});
                    },
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(sheetCtx),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _HomeTokens.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Apply Location',
                        style: GoogleFonts.commissioner(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showNotificationsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _HomeTokens.surfaceLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _HomeTokens.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Notifications',
                style: GoogleFonts.redHatDisplay(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _HomeTokens.onSurface,
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    'No new notifications yet.',
                    style: GoogleFonts.commissioner(
                      fontSize: 13.5,
                      color: _HomeTokens.onSurfaceVariant,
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
}

class _LocationAndPincodeDialog extends StatefulWidget {
  final String initialPincode;
  final String? initialMessage;
  final List<dynamic> backendLocations;

  const _LocationAndPincodeDialog({
    required this.initialPincode,
    this.initialMessage,
    required this.backendLocations,
  });

  @override
  State<_LocationAndPincodeDialog> createState() =>
      _LocationAndPincodeDialogState();
}

class _LocationAndPincodeDialogState extends State<_LocationAndPincodeDialog> {
  late final TextEditingController _pinController;
  bool _isBusyGps = false;
  bool _isBusyPin = false;
  String? _errorMsg;
  LocationResultStatus? _lastStatus;

  @override
  void initState() {
    super.initState();
    _pinController = TextEditingController(text: widget.initialPincode);
    _errorMsg = widget.initialMessage;
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _handleGps() async {
    setState(() {
      _isBusyGps = true;
      _errorMsg = null;
    });
    final res = await LocationService.requestPermissionAndGetLocation();
    if (!mounted) return;
    if (res.status == LocationResultStatus.granted && res.location != null) {
      Navigator.pop(context, res.location);
    } else {
      setState(() {
        _isBusyGps = false;
        _lastStatus = res.status;
        _errorMsg = res.message;
      });
    }
  }

  Future<void> _handlePincode() async {
    setState(() {
      _isBusyPin = true;
      _errorMsg = null;
    });
    final res = await LocationService.resolvePincode(
      _pinController.text,
      backendLocations: widget.backendLocations,
    );
    if (!mounted) return;
    if (res.status == LocationResultStatus.granted && res.location != null) {
      Navigator.pop(context, res.location);
    } else {
      setState(() {
        _isBusyPin = false;
        _errorMsg = res.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _HomeTokens.surfaceLowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 12, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _HomeTokens.primaryTint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.location_on_rounded,
              color: _HomeTokens.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Turn On Your Live Location',
              style: GoogleFonts.redHatDisplay(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: _HomeTokens.onSurface,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(
              Icons.close_rounded,
              color: _HomeTokens.onSurfaceVariant,
              size: 20,
            ),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Turn on your live location to discover the nearest resorts and water parks around you, or enter your 6-digit pincode.',
                style: GoogleFonts.commissioner(
                  fontSize: 13,
                  color: _HomeTokens.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              if (_errorMsg != null && _errorMsg!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFED7AA)),
                  ),
                  child: Text(
                    _errorMsg!,
                    style: GoogleFonts.commissioner(
                      fontSize: 12,
                      color: const Color(0xFF9A3412),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: (_isBusyGps || _isBusyPin) ? null : _handleGps,
                  icon: _isBusyGps
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.my_location_rounded, size: 18),
                  label: Text(
                    _isBusyGps
                        ? 'Turning on location...'
                        : 'Turn On Live Location',
                    style: GoogleFonts.commissioner(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _HomeTokens.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              if (_lastStatus == LocationResultStatus.serviceDisabled ||
                  _lastStatus == LocationResultStatus.deniedForever) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () {
                      if (_lastStatus == LocationResultStatus.serviceDisabled) {
                        LocationService.openLocationSettingsSafe();
                      } else {
                        LocationService.openAppSettingsSafe();
                      }
                    },
                    icon: const Icon(
                      Icons.settings_outlined,
                      size: 16,
                      color: _HomeTokens.primary,
                    ),
                    label: Text(
                      _lastStatus == LocationResultStatus.serviceDisabled
                          ? 'Open Location Settings'
                          : 'Open App Settings',
                      style: GoogleFonts.commissioner(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _HomeTokens.primary,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  const Expanded(
                    child: Divider(color: _HomeTokens.outlineVariant),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      'OR',
                      style: GoogleFonts.commissioner(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _HomeTokens.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const Expanded(
                    child: Divider(color: _HomeTokens.outlineVariant),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Enter Pincode',
                style: GoogleFonts.commissioner(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _HomeTokens.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _pinController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: 'Enter 6-digit pincode',
                  hintStyle: GoogleFonts.commissioner(
                    color: _HomeTokens.onSurfaceVariant,
                    fontSize: 13.5,
                  ),
                  prefixIcon: const Icon(
                    Icons.pin_drop_outlined,
                    color: _HomeTokens.primary,
                    size: 20,
                  ),
                  filled: true,
                  fillColor: _HomeTokens.surfaceLow,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: _HomeTokens.outlineVariant),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: _HomeTokens.outlineVariant),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: _HomeTokens.primary,
                      width: 1.5,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: (_isBusyGps || _isBusyPin) ? null : _handlePincode,
                  icon: _isBusyPin
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _HomeTokens.primary,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: Text(
                    _isBusyPin ? 'Checking pincode...' : 'Apply Pincode',
                    style: GoogleFonts.commissioner(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _HomeTokens.primary,
                    side: const BorderSide(
                      color: _HomeTokens.primary,
                      width: 1.2,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'Not now',
                    style: GoogleFonts.commissioner(
                      fontSize: 12.5,
                      color: _HomeTokens.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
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
