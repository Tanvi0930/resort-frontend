import 'package:flutter/material.dart';
import '../widgets/resort_image_widget.dart';
import '../utils/favorites_manager.dart';
import 'booking_screen.dart';

class UserResortDetailsScreen extends StatefulWidget {
  final dynamic resortData;
  const UserResortDetailsScreen({super.key, required this.resortData});

  @override
  State<UserResortDetailsScreen> createState() => _UserResortDetailsScreenState();
}

class _UserResortDetailsScreenState extends State<UserResortDetailsScreen> {
  bool _isFav = false;

  @override
  void initState() {
    super.initState();
    final name = widget.resortData['name']?.toString() ?? '';
    FavoritesManager.isFavorited(name).then((v) => setState(() => _isFav = v));
  }

  void _toggleFav() {
    final name = widget.resortData['name']?.toString() ?? '';
    FavoritesManager.toggleFavorite(name).then((v) => setState(() => _isFav = v));
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.resortData;
    final String name = data['name'] ?? 'Resort Name';
    final String location = data['location'] ?? 'Location';
    final double adultPrice = ((data['adultPrice'] ?? data['price'] ?? 0) as num).toDouble();
    final double childPrice = ((data['childPrice'] ?? (adultPrice * 0.5).roundToDouble()) as num).toDouble();
    final double rating = (data['rating'] ?? 4.9).toDouble();
    final int reviews = data['reviews'] ?? 312;
    final bool veg = data['veg'] ?? false;
    final bool nonVeg = data['nonVeg'] ?? false;
    final bool breakfast = data['breakfast'] ?? false;
    final bool breaksnacks = data['breaksnacks'] ?? false;
    final String category = data['category'] ?? '';
    final int rooms = data['rooms'] ?? 0;
    final int lockers = data['lockerNo'] ?? 0;
    final String serviceOption = data['serviceOption'] ?? '';
    final String phone = data['phone'] ?? '';
    final String email = data['email'] ?? '';

    final resortMap = data is Map<String, dynamic> ? data : Map<String, dynamic>.from(data as Map);
    final double sw = MediaQuery.of(context).size.width;
    final double s = sw / 390; // baseline: 390px (Pixel 7)

    return Scaffold(
      backgroundColor: const Color(0xFFF2F4F8),
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Stack(
                  children: [
                    ResortImageWidget(
                      resort: resortMap,
                      fit: BoxFit.cover,
                      height: 260,
                      width: double.infinity,
                    ),
                    // Back button
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 8,
                      left: 12,
                      child: _circleButton(
                        Icons.arrow_back,
                        () => Navigator.pop(context),
                      ),
                    ),
                    // Wishlist button
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 8,
                      right: 12,
                      child: _circleButton(
                        _isFav ? Icons.favorite : Icons.favorite_border,
                        _toggleFav,
                        iconColor: _isFav ? Colors.red : Colors.black87,
                      ),
                    ),
                    // Photo counter
                    Positioned(
                      bottom: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          '1 / 8 Photos',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Category + Rating
                      _card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (category.isNotEmpty) ...[
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE8F4FD),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(color: const Color(0xFF90CAF9)),
                                      ),
                                      child: Text(
                                        category,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: const Color(0xFF1565C0),
                                          fontSize: 12 * s,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                const Icon(Icons.star, color: Colors.amber, size: 16),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    '$rating ★ ($reviews reviews)',
                                    style: TextStyle(fontSize: 13 * s, fontWeight: FontWeight.w600),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              name,
                              style: TextStyle(
                                fontSize: 17 * s,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF1A1A1A),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(Icons.location_on_outlined, color: Colors.grey, size: 13 * s),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(
                                    location,
                                    style: TextStyle(color: Colors.grey, fontSize: 12 * s),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Price + Rooms row
                      _card(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _priceCol('Adult', '₹${adultPrice.toInt()}', s: s),
                            _divider(),
                            _priceCol('Child (4–12)', '₹${childPrice.toInt()}', s: s),
                            _divider(),
                            _priceCol('Available', '$rooms Rooms', valueColor: const Color(0xFF1565C0), valueFontSize: 13, s: s),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Amenities
                      _card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Included Amenities & Services',
                              style: TextStyle(fontSize: 13 * s, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 12),
                            _amenityGrid([
                              if (veg || nonVeg)
                                _AmenityItem(
                                  Icons.restaurant,
                                  veg && nonVeg ? 'Veg & Non-Veg Buffet' : veg ? 'Veg Buffet' : 'Non-Veg Buffet',
                                ),
                              if (breakfast || breaksnacks)
                                _AmenityItem(
                                  Icons.free_breakfast,
                                  breakfast && breaksnacks ? 'Breakfast & Snacks' : breakfast ? 'Breakfast Included' : 'Snacks Included',
                                ),
                              if (lockers > 0)
                                _AmenityItem(Icons.lock_outline, '$lockers Digital Lockers'),
                              if (serviceOption.isNotEmpty)
                                _AmenityItem(Icons.pool, serviceOption),
                            ], s: s),
                          ],
                        ),
                      ),

                      // Property Contact
                      if (phone.isNotEmpty || email.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _card(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Property Contact',
                                style: TextStyle(fontSize: 13 * s, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 6),
                              if (phone.isNotEmpty)
                                Text(
                                  'Front Desk: $phone',
                                  style: TextStyle(color: Colors.black54, fontSize: 12 * s),
                                ),
                              if (email.isNotEmpty)
                                Text(
                                  email,
                                  style: TextStyle(color: Colors.black54, fontSize: 12 * s),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Bottom bar
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    offset: const Offset(0, -4),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: '₹${adultPrice.toInt()}',
                          style: TextStyle(
                            fontSize: 20 * s,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF1A1A1A),
                          ),
                        ),
                        TextSpan(
                          text: ' / adult',
                          style: TextStyle(fontSize: 13 * s, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BookingScreen(resortData: widget.resortData),
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D6E5A),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                    ),
                    child: Text(
                      'Book Now',
                      style: TextStyle(fontSize: 14 * s, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _circleButton(IconData icon, VoidCallback onTap, {Color iconColor = Colors.black87}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _priceCol(String label, String value, {Color? valueColor, double valueFontSize = 15, required double s}) {
    return Column(
      children: [
        Text(label, style: TextStyle(color: Colors.grey, fontSize: 11 * s)),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: valueFontSize * s,
            fontWeight: FontWeight.bold,
            color: valueColor ?? const Color(0xFF1A1A1A),
          ),
        ),
      ],
    );
  }

  Widget _divider() {
    return Container(height: 36, width: 1, color: Colors.grey.shade200);
  }

  Widget _amenityGrid(List<_AmenityItem> items, {required double s}) {
    if (items.isEmpty) {
      return Text('No amenities listed.', style: TextStyle(color: Colors.grey, fontSize: 12 * s));
    }
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 3.5,
      children: items.map((item) => _amenityTile(item, s)).toList(),
    );
  }

  Widget _amenityTile(_AmenityItem item, double s) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F4F8),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(item.icon, size: 14 * s, color: const Color(0xFF1565C0)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              item.label,
              style: TextStyle(fontSize: 11 * s, fontWeight: FontWeight.w500),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _AmenityItem {
  final IconData icon;
  final String label;
  const _AmenityItem(this.icon, this.label);
}
