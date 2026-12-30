import 'package:flutter/material.dart';
import '../../widgets/resort_image_widget.dart';
import 'add_resort_screen.dart';

class OwnerResortDetailsView extends StatefulWidget {
  final List<Map<String, dynamic>> resorts;
  final List<Map<String, dynamic>> locations;
  final bool isAdmin;
  final ValueChanged<Map<String, dynamic>> onResortAdded;
  final Function(int, Map<String, dynamic>) onResortUpdated;
  final ValueChanged<int> onResortDeleted;

  const OwnerResortDetailsView({
    super.key,
    required this.resorts,
    required this.locations,
    this.isAdmin = false,
    required this.onResortAdded,
    required this.onResortUpdated,
    required this.onResortDeleted,
  });

  @override
  State<OwnerResortDetailsView> createState() => _OwnerResortDetailsViewState();
}

class _OwnerResortDetailsViewState extends State<OwnerResortDetailsView> {
  String _searchQuery = '';
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> get _filteredResorts {
    if (_searchQuery.isEmpty) return widget.resorts;
    return widget.resorts.where((r) {
      final name = (r['name'] ?? '').toString().toLowerCase();
      final location = (r['location'] ?? '').toString().toLowerCase();
      final query = _searchQuery.toLowerCase();
      return name.contains(query) || location.contains(query);
    }).toList();
  }

  Future<void> _openAddResortScreen({int? index, Map<String, dynamic>? resort}) async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (context) => AddResortScreen(
          locations: widget.locations,
          resortToEdit: resort,
        ),
      ),
    );

    if (result != null) {
      if (index != null && resort != null) {
        widget.onResortUpdated(index, result);
      } else {
        widget.onResortAdded(result);
      }
    }
  }

  void _showDeleteConfirmDialog(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Resort',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E2D27))),
        content: const Text(
            'Are you sure you want to delete this resort? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE57373),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(context);
              widget.onResortDeleted(index);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredResorts;
    final isMobile = MediaQuery.of(context).size.width < 600;

    final searchBar = Container(
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (val) => setState(() => _searchQuery = val),
        decoration: const InputDecoration(
          hintText: 'Search resorts by name or location...',
          hintStyle: TextStyle(fontSize: 13, color: Colors.grey),
          prefixIcon: Icon(Icons.search, size: 18, color: Colors.grey),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );

    final addButton = widget.isAdmin
        ? ElevatedButton.icon(
            onPressed: () => _openAddResortScreen(),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add Resort Details'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F4C43),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
          )
        : const SizedBox.shrink();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    searchBar,
                    if (widget.isAdmin) const SizedBox(height: 12),
                    if (widget.isAdmin) addButton,
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: searchBar),
                    if (widget.isAdmin) const SizedBox(width: 16),
                    if (widget.isAdmin) addButton,
                  ],
                ),
          const SizedBox(height: 20),

          // Resort Cards Grid
          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(60),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Center(
                child: Column(
                  children: [
                    const Icon(Icons.villa_outlined, size: 60, color: Colors.grey),
                    const SizedBox(height: 12),
                    const Text('No resorts found',
                        style: TextStyle(
                            fontSize: 16, color: Color(0xFF1E2D27),
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(widget.isAdmin ? 'Add your first resort to get started' : 'You currently have no resort details to display.',
                        style: const TextStyle(fontSize: 13, color: Colors.grey)),
                  ],
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final isDesktop = constraints.maxWidth > 900;

                if (!isDesktop) {
                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 16),
                    itemBuilder: (context, i) {
                      final resort = filtered[i];
                      final originalIndex = widget.resorts.indexWhere((r) => 
                        (r['id'] != null && resort['id'] != null && r['id'].toString() == resort['id'].toString()) ||
                        (r['name'] == resort['name'])
                      );
                      final validIndex = originalIndex != -1 ? originalIndex : i;
                      return _buildResortCard(resort, validIndex);
                    },
                  );
                }

                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    childAspectRatio: 1.3,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, i) {
                    final resort = filtered[i];
                    final originalIndex = widget.resorts.indexWhere((r) => 
                      (r['id'] != null && resort['id'] != null && r['id'].toString() == resort['id'].toString()) ||
                      (r['name'] == resort['name'])
                    );
                    final validIndex = originalIndex != -1 ? originalIndex : i;
                    return _buildResortCard(resort, validIndex);
                  },
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildDetailText(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.grey.shade600),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoText(String text, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF3E7C59).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: const Color(0xFF3E7C59)),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF3E7C59)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResortCard(Map<String, dynamic> resort, int index) {
    final rating = (resort['rating'] as num? ?? 0).toDouble();
    final rooms = resort['rooms'] ?? 0;
    final lockerNo = resort['lockerNo'] ?? 0;
    final num? aP = resort['adultPrice'] as num?;
    final num? cP = resort['childPrice'] as num?;
    final num? pP = resort['price'] as num?;

    final adultPrice = (aP ?? pP ?? 0).toInt();
    final childPrice = (cP ?? (adultPrice * 0.6).round()).toInt();

    List<String> foodOptions = [];
    if (resort['foodDetails'] != null) {
      if (resort['foodDetails']['veg'] == true) foodOptions.add('Veg');
      if (resort['foodDetails']['nonVeg'] == true) foodOptions.add('Non-Veg');
      if (resort['foodDetails']['breakfast'] == true) foodOptions.add('Breakfast');
      if (resort['foodDetails']['breaksnacks'] == true) foodOptions.add('Snacks');
    }
    String foodStr = foodOptions.isEmpty ? 'None' : foodOptions.join(', ');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            child: ResortImageWidget(
              resort: resort,
              height: 160,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        resort['name'] ?? 'Unnamed Resort',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.grey.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          childPrice > 0 ? 'Adult: ₹$adultPrice | Child: ₹$childPrice' : '₹$adultPrice / pax',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    _buildDetailText(Icons.location_on_outlined, resort['location'] ?? ''),
                    if ((resort['contactNo'] ?? '').isNotEmpty) _buildDetailText(Icons.phone_outlined, resort['contactNo'].toString()),
                    if ((resort['email'] ?? '').isNotEmpty) _buildDetailText(Icons.email_outlined, resort['email'].toString()),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if ((resort['category'] ?? '').isNotEmpty)
                      _buildInfoText(resort['category'].toString(), Icons.category_outlined),
                    _buildInfoText('$rooms Rooms', Icons.bed_outlined),
                    _buildInfoText('$lockerNo Lockers', Icons.lock_outline),
                    if ((resort['serviceOption'] ?? '').isNotEmpty)
                      _buildInfoText(resort['serviceOption'].toString(), Icons.room_service_outlined),
                    _buildInfoText(foodStr, Icons.restaurant_menu),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1, thickness: 0.5),
                ),
                Row(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_rounded, size: 18, color: Color(0xFFE5A93C)),
                        const SizedBox(width: 4),
                        Text(
                          rating.toStringAsFixed(1),
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87),
                        ),
                      ],
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => _showDeleteConfirmDialog(index),
                      icon: const Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                      label: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () => _openAddResortScreen(index: index, resort: resort),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3E7C59),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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

  Widget _buildImagePlaceholder() {
    return Container(
      height: 160,
      width: double.infinity,
      color: const Color(0xFFF0F4F2),
      child: const Center(
        child: Icon(Icons.villa_outlined, size: 48, color: Color(0xFF3E7C59)),
      ),
    );
  }
}
