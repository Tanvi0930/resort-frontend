import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../api_configue.dart';
import '../utils/favorites_manager.dart';
import '../widgets/resort_image_widget.dart';
import 'user_resort_details_screen.dart';

class ExploreTab extends StatefulWidget {
  final String userName;
  const ExploreTab({super.key, required this.userName});

  @override
  State<ExploreTab> createState() => _ExploreTabState();
}

class _ExploreTabState extends State<ExploreTab> {
  List<dynamic> _allResorts = [];
  List<dynamic> _filteredResorts = [];
  List<String> _wishlistedResorts = [];
  bool _isLoading = true;
  String _selectedSort = 'Nearest';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _fetchData();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    final favs = await FavoritesManager.getFavorites();
    if (!mounted) return;
    setState(() => _wishlistedResorts = favs);
  }

  Future<void> _toggleFavorite(String name) async {
    final isFav = await FavoritesManager.toggleFavorite(name);
    if (!mounted) return;
    setState(() {
      if (isFav) {
        _wishlistedResorts.add(name);
      } else {
        _wishlistedResorts.remove(name);
      }
    });
  }

  Future<void> _fetchData() async {
    try {
      final res = await http.get(Uri.parse('${ApiConfigue.baseUrl}/api/resorts'));
      List<dynamic> fetched = [];
      if (res.statusCode == 200) fetched = json.decode(res.body) as List<dynamic>;
      setState(() {
        _allResorts = fetched;
        _isLoading = false;
        _applyFilters();
      });
    } catch (e) {
      setState(() {
        _allResorts = [];
        _isLoading = false;
        _applyFilters();
      });
    }
  }

  void _onSearchChanged(String query) {
    _searchQuery = query;
    _applyFilters();
  }

  void _applyFilters() {
    List<dynamic> temp = List.from(_allResorts);
    if (_searchQuery.isNotEmpty) {
      temp = temp.where((r) {
        final name = r['name']?.toString().toLowerCase() ?? '';
        final loc = r['location']?.toString().toLowerCase() ?? '';
        final cat = r['category']?.toString().toLowerCase() ?? '';
        return name.contains(_searchQuery.toLowerCase()) ||
            loc.contains(_searchQuery.toLowerCase()) ||
            cat.contains(_searchQuery.toLowerCase());
      }).toList();
    }
    if (_selectedSort == 'Popular') {
      temp.sort((a, b) => ((b['rating'] ?? 0.0) as num).compareTo((a['rating'] ?? 0.0) as num));
    } else if (_selectedSort == 'Lowest Price') {
      temp.sort((a, b) => ((a['adultPrice'] ?? a['price'] ?? 0) as num).compareTo((b['adultPrice'] ?? b['price'] ?? 0) as num));
    } else if (_selectedSort == 'Highest Price') {
      temp.sort((a, b) => ((b['adultPrice'] ?? b['price'] ?? 0) as num).compareTo((a['adultPrice'] ?? a['price'] ?? 0) as num));
    }
    setState(() => _filteredResorts = temp);
  }

  void _showSortSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(width: 36, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 16),
            const Text('Sort By', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ...['Nearest', 'Popular', 'Lowest Price', 'Highest Price'].map((s) {
              final sel = _selectedSort == s;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s, style: TextStyle(fontWeight: sel ? FontWeight.bold : FontWeight.normal, color: sel ? const Color(0xFF0D6E5A) : const Color(0xFF0F172A))),
                trailing: sel ? const Icon(Icons.check, color: Color(0xFF0D6E5A)) : null,
                onTap: () {
                  Navigator.pop(context);
                  setState(() { _selectedSort = s; _applyFilters(); });
                },
              );
            }),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F4F8),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: Color(0xFF0D6E5A)))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _fetchData,
                      color: const Color(0xFF0D6E5A),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                        children: [
                          _buildSearchBar(),
                          _buildSubtitle(),
                          ..._filteredResorts.isEmpty
                              ? [_buildEmptyState()]
                              : _filteredResorts.map((r) => _buildResortRow(r)).toList(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.location_on, color: Color(0xFF0D6E5A), size: 14),
                  const SizedBox(width: 4),
                  const Text('WITHIN 50 KM', style: TextStyle(fontSize: 11, color: Color(0xFF0D6E5A), fontWeight: FontWeight.w600, letterSpacing: 0.5)),
                ],
              ),
              const SizedBox(height: 2),
              const Text('Nearby Resorts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
            ],
          ),
          GestureDetector(
            onTap: _showSortSheet,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(20),
                color: Colors.white,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.tune, size: 14, color: Color(0xFF0F172A)),
                  const SizedBox(width: 4),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 80),
                    child: Text(
                      _selectedSort,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.keyboard_arrow_down, size: 14, color: Color(0xFF0F172A)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: TextField(
          onChanged: _onSearchChanged,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search, color: Colors.grey, size: 20),
            hintText: 'Search nearby resorts or amenities...',
            hintStyle: TextStyle(fontSize: 13, color: Colors.grey),
            border: InputBorder.none,
            isDense: true,
            contentPadding: EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ),
    );
  }

  Widget _buildSubtitle() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: RichText(
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              text: TextSpan(
                style: const TextStyle(fontSize: 12, color: Colors.grey),
                children: [
                  const TextSpan(text: 'Showing all '),
                  TextSpan(text: 'coastal', style: TextStyle(color: Colors.blue.shade700, fontWeight: FontWeight.w600)),
                  const TextSpan(text: ' & '),
                  TextSpan(text: 'hill', style: TextStyle(color: Colors.blue.shade700, fontWeight: FontWeight.w600)),
                  const TextSpan(text: ' stays'),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text('${_filteredResorts.length} nearby', style: const TextStyle(fontSize: 12, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildResortRow(dynamic resort) {
    final name = resort['name'] ?? 'Resort';
    final location = resort['location'] ?? '';
    final adultPrice = ((resort['adultPrice'] ?? resort['price'] ?? 0) as num).toDouble();
    final childPrice = ((resort['childPrice'] ?? (adultPrice * 0.5)) as num).toDouble();
    final rating = (resort['rating'] ?? 4.5).toDouble();
    final bool hasLockers = (resort['lockerNo'] ?? 0) > 0;
    final bool hasFreeLockers = hasLockers;
    final String? discount = resort['discount']?.toString();
    final bool isWishlisted = _wishlistedResorts.contains(name);
    final resortMap = resort is Map<String, dynamic> ? resort : Map<String, dynamic>.from(resort as Map);

    // Fake distance for display (index-based simulation)
    final int idx = _filteredResorts.indexOf(resort);
    final double dist = 1.8 + idx * 3.2;
    final String distStr = '${dist.toStringAsFixed(1)} km away';

    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => UserResortDetailsScreen(resortData: resort))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: ResortImageWidget(resort: resortMap, height: 80, width: 80, fit: BoxFit.cover),
            ),
            const SizedBox(width: 12),

            // Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber, size: 13),
                          const SizedBox(width: 2),
                          Text(rating.toStringAsFixed(1), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text('$distStr · $location', style: const TextStyle(fontSize: 11, color: Colors.grey), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    runSpacing: 2,
                    children: [
                      Text('₹${adultPrice.toInt()} / adult', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0D6E5A))),
                      const Text('·', style: TextStyle(color: Colors.grey, fontSize: 12)),
                      Text('₹${childPrice.toInt()} / child', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Tags row
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (discount != null && discount.isNotEmpty)
                        _tag(discount, const Color(0xFFFFEEEE), const Color(0xFFE53935)),
                      if (hasFreeLockers)
                        _tag('Free Lockers', const Color(0xFFE8F5E9), const Color(0xFF2E7D32)),
                      if (resort['kidsFree'] == true)
                        _tag('Kids Free', const Color(0xFFE3F2FD), const Color(0xFF1565C0)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tag(String label, Color bg, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: textColor)),
    );
  }

  Widget _buildEmptyState() {
    return const Padding(
      padding: EdgeInsets.only(top: 60),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.search_off_outlined, size: 60, color: Colors.grey),
            SizedBox(height: 12),
            Text('No Resorts Found', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
            SizedBox(height: 6),
            Text('Try a different search or filter.', style: TextStyle(fontSize: 13, color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}
