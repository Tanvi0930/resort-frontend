import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import '../api_configue.dart';
import '../utils/favorites_manager.dart';
import '../widgets/resort_image_widget.dart';
import 'user_resort_details_screen.dart';

class _WishlistTokens {
  static const Color primary = Color(0xFF005F57);
  static const Color goldCta = Color(0xFFD0A45A);
  static const Color onGoldCta = Color(0xFF281900);
  static const Color starColor = Color(0xFF7B5815);
  static const Color error = Color(0xFFBA1A1A);
  static const Color surface = Color(0xFFF7FAFA);
  static const Color surfaceLowest = Color(0xFFFFFFFF);
  static const Color surfaceContainer = Color(0xFFEBEEEE);
  static const Color onSurface = Color(0xFF181C1D);
  static const Color onSurfaceVariant = Color(0xFF3E4947);
  static const Color outlineVariant = Color(0xFFBDC9C6);
}

class WishlistTab extends StatefulWidget {
  final String userName;
  final VoidCallback? onBack;
  final VoidCallback? onExplore;
  final VoidCallback? onFavoritesChanged;

  const WishlistTab({
    super.key,
    required this.userName,
    this.onBack,
    this.onExplore,
    this.onFavoritesChanged,
  });

  @override
  State<WishlistTab> createState() => _WishlistTabState();
}

class _WishlistTabState extends State<WishlistTab> {
  List<Map<String, dynamic>> _wishlistedResorts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    try {
      final res = await http.get(Uri.parse('${ApiConfigue.baseUrl}/api/resorts'));
      List<dynamic> fetchedResorts = [];
      if (res.statusCode == 200) {
        fetchedResorts = json.decode(res.body) as List<dynamic>;
      }

      final favorites = await FavoritesManager.getFavorites();
      final wishlisted = fetchedResorts
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((resort) => favorites.contains((resort['name'] ?? '').toString()))
          .toList();

      if (!mounted) return;
      setState(() {
        _wishlistedResorts = wishlisted;
        _isLoading = false;
      });
      widget.onFavoritesChanged?.call();
    } catch (e) {
      debugPrint('Error loading wishlist: $e');
      if (!mounted) return;
      setState(() {
        _wishlistedResorts = [];
        _isLoading = false;
      });
    }
  }

  Future<void> _removeFavorite(String resortName) async {
    await FavoritesManager.toggleFavorite(resortName);
    if (!mounted) return;
    setState(() {
      _wishlistedResorts.removeWhere((r) => (r['name'] ?? '').toString() == resortName);
    });
    widget.onFavoritesChanged?.call();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed "$resortName" from Wishlist'),
        duration: const Duration(seconds: 1),
      ),
    );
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

  String _buildSubtitle(Map<String, dynamic> resort) {
    final parts = <String>[];
    final breakfast = resort['breakfast'] == true;
    final snacks = resort['breaksnacks'] == true;
    final veg = resort['veg'] == true;
    final nonVeg = resort['nonVeg'] == true;
    final category = (resort['category'] ?? '').toString().trim();
    final rooms = resort['rooms'];

    if (breakfast && snacks) {
      parts.add('Breakfast & snacks');
    } else if (breakfast) {
      parts.add('Breakfast included');
    } else if (snacks) {
      parts.add('Snacks included');
    } else if (veg && nonVeg) {
      parts.add('Veg & Non-Veg dining');
    } else if (veg) {
      parts.add('Pure Veg dining');
    }

    if (category.isNotEmpty) {
      parts.add(category);
    } else if (rooms is num && rooms > 0) {
      parts.add('${rooms.toInt()} rooms');
    }

    if (parts.isEmpty) {
      final loc = (resort['location'] ?? '').toString().trim();
      return loc.isNotEmpty ? loc : 'Verified property';
    }
    return parts.join(' • ');
  }

  String _badgeLabel(Map<String, dynamic> resort) {
    final loc = (resort['location'] ?? '').toString().trim();
    if (loc.isEmpty) return 'Verified';
    final city = loc.split(',').first.trim();
    return city.isNotEmpty ? 'Verified • $city' : 'Verified';
  }

  void _showNotificationsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _WishlistTokens.surfaceLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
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
                  color: _WishlistTokens.outlineVariant,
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
                color: _WishlistTokens.onSurface,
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
                    color: _WishlistTokens.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = _wishlistedResorts.length;

    return Scaffold(
      backgroundColor: _WishlistTokens.surface,
      body: Column(
        children: [
          _buildStickyHeader(),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: _WishlistTokens.primary),
                  )
                : RefreshIndicator(
                    onRefresh: _fetchData,
                    color: _WishlistTokens.primary,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Saved Wishlist',
                            style: GoogleFonts.redHatDisplay(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: _WishlistTokens.onSurface,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$count verified resort${count == 1 ? '' : 's'} saved',
                            style: GoogleFonts.commissioner(
                              fontSize: 13,
                              color: _WishlistTokens.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (_wishlistedResorts.isEmpty)
                            _buildEmptyState()
                          else
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _wishlistedResorts.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 16),
                              itemBuilder: (context, index) =>
                                  _buildSavedResortCard(_wishlistedResorts[index]),
                            ),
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
    return Container(
      decoration: BoxDecoration(
        color: _WishlistTokens.surfaceLowest,
        border: Border(
          bottom: BorderSide(
            color: _WishlistTokens.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Material(
                color: _WishlistTokens.surfaceLowest,
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: () {
                    if (widget.onBack != null) {
                      widget.onBack!();
                    } else if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                    }
                  },
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: _WishlistTokens.outlineVariant),
                    ),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      size: 20,
                      color: _WishlistTokens.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Wishlist',
                  style: GoogleFonts.redHatDisplay(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _WishlistTokens.onSurface,
                  ),
                ),
              ),
              Stack(
                children: [
                  Material(
                    color: _WishlistTokens.surfaceLowest,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: _showNotificationsSheet,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: _WishlistTokens.outlineVariant),
                        ),
                        child: const Icon(
                          Icons.notifications_none_rounded,
                          size: 20,
                          color: _WishlistTokens.onSurface,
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
                        color: _WishlistTokens.primary,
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

  Widget _buildSavedResortCard(Map<String, dynamic> resort) {
    final name = (resort['name'] ?? 'Resort').toString();
    final rating = (resort['rating'] is num)
        ? (resort['rating'] as num).toDouble()
        : (double.tryParse(resort['rating']?.toString() ?? '') ?? 0.0);
    final price = resort['adultPrice'] ?? resort['price'] ?? 0;

    return Material(
      color: _WishlistTokens.surfaceLowest,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => UserResortDetailsScreen(resortData: resort),
            ),
          ).then((_) => _fetchData());
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _WishlistTokens.outlineVariant.withValues(alpha: 0.6),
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
              // Card Image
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
                        color: _WishlistTokens.surfaceContainer,
                        child: const Center(
                          child: Icon(
                            Icons.villa_outlined,
                            size: 42,
                            color: _WishlistTokens.primary,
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
                          color: _WishlistTokens.surfaceLowest.withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _badgeLabel(resort),
                          style: GoogleFonts.commissioner(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _WishlistTokens.primary,
                          ),
                        ),
                      ),
                    ),
                    // Top-right Remove Heart Button
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Material(
                        color: _WishlistTokens.surfaceLowest.withValues(alpha: 0.95),
                        shape: const CircleBorder(),
                        child: InkWell(
                          onTap: () => _removeFavorite(name),
                          customBorder: const CircleBorder(),
                          child: const SizedBox(
                            width: 36,
                            height: 36,
                            child: Icon(
                              Icons.favorite_rounded,
                              size: 18,
                              color: _WishlistTokens.error,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Card Content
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
                                  color: _WishlistTokens.onSurface,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _buildSubtitle(resort),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.commissioner(
                                  fontSize: 13,
                                  color: _WishlistTokens.onSurfaceVariant,
                                ),
                              ),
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
                              color: _WishlistTokens.starColor,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              rating > 0 ? rating.toStringAsFixed(1) : 'New',
                              style: GoogleFonts.commissioner(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _WishlistTokens.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(
                      height: 1,
                      color: _WishlistTokens.outlineVariant.withValues(alpha: 0.45),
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
                                    color: _WishlistTokens.primary,
                                  ),
                                ),
                                TextSpan(
                                  text: ' / person',
                                  style: GoogleFonts.commissioner(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                    color: _WishlistTokens.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    UserResortDetailsScreen(resortData: resort),
                              ),
                            ).then((_) => _fetchData());
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _WishlistTokens.goldCta,
                            foregroundColor: _WishlistTokens.onGoldCta,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            'Book Now',
                            style: GoogleFonts.commissioner(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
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
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 38),
      decoration: BoxDecoration(
        color: _WishlistTokens.surfaceLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _WishlistTokens.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: _WishlistTokens.surfaceContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.favorite_border_rounded,
              size: 26,
              color: _WishlistTokens.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'No saved resorts yet',
            style: GoogleFonts.redHatDisplay(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: _WishlistTokens.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap the heart icon on any resort to save it here for later.',
            textAlign: TextAlign.center,
            style: GoogleFonts.commissioner(
              fontSize: 13,
              color: _WishlistTokens.onSurfaceVariant,
            ),
          ),
          if (widget.onExplore != null) ...[
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: widget.onExplore,
              style: ElevatedButton.styleFrom(
                backgroundColor: _WishlistTokens.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Explore Resorts',
                style: GoogleFonts.commissioner(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
