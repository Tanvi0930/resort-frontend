import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AdminLocationsView extends StatefulWidget {
  final List<Map<String, dynamic>> locations;
  final List<String> defaultStates;
  final ValueChanged<Map<String, dynamic>> onLocationAdded;
  final Function(int, Map<String, dynamic>) onLocationUpdated;
  final ValueChanged<int> onLocationDeleted;
  final VoidCallback? onBack;

  const AdminLocationsView({
    super.key,
    required this.locations,
    this.defaultStates = const [],
    required this.onLocationAdded,
    required this.onLocationUpdated,
    required this.onLocationDeleted,
    this.onBack,
  });

  @override
  State<AdminLocationsView> createState() => _AdminLocationsViewState();
}

class _AdminLocationsViewState extends State<AdminLocationsView> {
  int _selectedSubTab = 0; // 0 = State, 1 = City
  String _searchQuery = '';
  final _searchController = TextEditingController();
  final Set<String> _customStates = {};

  List<String> get _allStates {
    final set = <String>{};
    for (var l in widget.locations) {
      final st = l['state']?.toString().trim();
      if (st != null && st.isNotEmpty) {
        set.add(st);
      }
    }
    for (var st in widget.defaultStates) {
      if (st.isNotEmpty) {
        set.add(st.trim());
      }
    }
    set.addAll(_customStates);
    final list = set.toList()..sort();
    return list;
  }

  List<String> get _filteredStates {
    final states = _allStates;
    if (_searchQuery.isEmpty) return states;
    final q = _searchQuery.toLowerCase();
    return states.where((s) => s.toLowerCase().contains(q)).toList();
  }

  List<Map<String, dynamic>> get _filteredCities {
    if (_searchQuery.isEmpty) return widget.locations;
    return widget.locations.where((l) {
      final city = (l['city'] ?? '').toString().toLowerCase();
      final state = (l['state'] ?? '').toString().toLowerCase();
      final pin = (l['pin'] ?? '').toString().toLowerCase();
      final query = _searchQuery.toLowerCase();
      return city.contains(query) || state.contains(query) || pin.contains(query);
    }).toList();
  }

  int _getCityCountForState(String stateName) {
    return widget.locations
        .where((l) => (l['state'] ?? '').toString().trim().toLowerCase() == stateName.trim().toLowerCase())
        .length;
  }

  void _showStateFormDialog({String? oldState}) {
    final isEditing = oldState != null;
    final stateController = TextEditingController(text: isEditing ? oldState : '');

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isEditing ? 'Edit State' : 'Add State',
            style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: const Color(0xFF1E2D27)),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDialogField(stateController, 'State Name', Icons.map_outlined),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                final newName = stateController.text.trim();
                if (newName.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please enter state name')),
                  );
                  return;
                }

                setState(() {
                  if (isEditing) {
                    _customStates.remove(oldState);
                    _customStates.add(newName);
                    for (int i = 0; i < widget.locations.length; i++) {
                      if ((widget.locations[i]['state'] ?? '').toString().trim().toLowerCase() == oldState.trim().toLowerCase()) {
                        final updatedLoc = Map<String, dynamic>.from(widget.locations[i]);
                        updatedLoc['state'] = newName;
                        widget.onLocationUpdated(i, updatedLoc);
                      }
                    }
                  } else {
                    _customStates.add(newName);
                  }
                });

                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F4C43),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(
                isEditing ? 'Save' : 'Add State',
                style: GoogleFonts.inter(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showCityFormDialog({int? index, Map<String, dynamic>? loc}) {
    final isEditing = index != null && loc != null;

    final availableStates = List<String>.from(_allStates);
    String selectedState = isEditing
        ? (loc['state'] ?? '')
        : (availableStates.isNotEmpty ? availableStates.first : '');
    bool isCustomState = availableStates.isEmpty || selectedState.isEmpty;

    final customStateController = TextEditingController(text: isCustomState ? selectedState : '');
    final cityController = TextEditingController(text: isEditing ? loc['city'] : '');
    final pinController = TextEditingController(text: isEditing ? loc['pin'] : '');

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final stateOptions = [...availableStates, '+ Add New State'];

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Text(
                isEditing ? 'Edit City' : 'Add City',
                style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: const Color(0xFF1E2D27)),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- First Field: State Selection or Text Input ---
                    if (!isCustomState && availableStates.isNotEmpty) ...[
                      Text(
                        'Select State',
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF1E2D27)),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: availableStates.contains(selectedState) ? selectedState : availableStates.first,
                        isExpanded: true,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.map_outlined, size: 18, color: Colors.grey),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Colors.grey.shade200),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Colors.grey.shade200),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Color(0xFF0F4C43), width: 1.5),
                          ),
                          filled: true,
                          fillColor: const Color(0xFFFAFAFA),
                          contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                        ),
                        items: stateOptions.map((st) {
                          return DropdownMenuItem<String>(
                            value: st,
                            child: Text(
                              st,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: st == '+ Add New State' ? const Color(0xFF0F4C43) : const Color(0xFF1E2D27),
                                fontWeight: st == '+ Add New State' ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val == '+ Add New State') {
                            setDialogState(() {
                              isCustomState = true;
                              selectedState = '';
                            });
                          } else if (val != null) {
                            setDialogState(() {
                              selectedState = val;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                    ] else ...[
                      _buildDialogField(customStateController, 'State Name', Icons.map_outlined),
                      const SizedBox(height: 14),
                    ],

                    // --- Second Field: City Input ---
                    _buildDialogField(cityController, 'City Name', Icons.location_city_outlined),
                    const SizedBox(height: 12),

                    // --- Third Field: Pin Code Input ---
                    _buildDialogField(pinController, 'Pin Code', Icons.pin_drop_outlined, isNumber: true),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('Cancel', style: GoogleFonts.inter(color: Colors.grey)),
                ),
                ElevatedButton(
                  onPressed: () {
                    final finalState = isCustomState ? customStateController.text.trim() : selectedState;
                    final city = cityController.text.trim();
                    final pin = pinController.text.trim();

                    if (finalState.isEmpty || city.isEmpty || pin.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Please enter state name, city & pin code')),
                      );
                      return;
                    }

                    final data = {
                      'id': isEditing ? loc['id'] : '',
                      'city': city,
                      'state': finalState,
                      'pin': pin,
                    };

                    if (isEditing) {
                      widget.onLocationUpdated(index, data);
                    } else {
                      widget.onLocationAdded(data);
                    }

                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F4C43),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: Text(
                    isEditing ? 'Save' : 'Add City',
                    style: GoogleFonts.inter(color: Colors.white),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDeleteStateConfirmDialog(String stateName) {
    final count = _getCityCountForState(stateName);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Delete State', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: const Color(0xFF1E2D27))),
        content: Text('Are you sure you want to remove state "$stateName"? ($count cities associated with it)'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: GoogleFonts.inter(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _customStates.remove(stateName);
              });
              for (int i = widget.locations.length - 1; i >= 0; i--) {
                final l = widget.locations[i];
                if ((l['state'] ?? '').toString().trim().toLowerCase() == stateName.trim().toLowerCase()) {
                  widget.onLocationDeleted(i);
                }
              }
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: Text('Delete', style: GoogleFonts.inter(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmDialog(Map<String, dynamic> loc) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Delete Location', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: const Color(0xFF1E2D27))),
        content: Text('Are you sure you want to delete ${loc['city']}, ${loc['state']}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: GoogleFonts.inter(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              final originalIndex = widget.locations.indexOf(loc);
              if (originalIndex != -1) {
                widget.onLocationDeleted(originalIndex);
              }
              setState(() {});
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: Text('Delete', style: GoogleFonts.inter(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 800;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.onBack != null) ...[
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Color(0xFF1E2D27)),
                    onPressed: widget.onBack,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Locations Management',
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1E2D27),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],

            // Subtabs Bar: State vs City
            Container(
              height: 48,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _selectedSubTab = 0),
                      borderRadius: BorderRadius.circular(10),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        decoration: BoxDecoration(
                          color: _selectedSubTab == 0 ? const Color(0xFF0F4C43) : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: _selectedSubTab == 0
                              ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 4, offset: const Offset(0, 2))]
                              : [],
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.map_outlined,
                              size: 18,
                              color: _selectedSubTab == 0 ? Colors.white : Colors.grey.shade700,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'State (${_allStates.length})',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: _selectedSubTab == 0 ? Colors.white : Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _selectedSubTab = 1),
                      borderRadius: BorderRadius.circular(10),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        decoration: BoxDecoration(
                          color: _selectedSubTab == 1 ? const Color(0xFF0F4C43) : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: _selectedSubTab == 1
                              ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 4, offset: const Offset(0, 2))]
                              : [],
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.location_city_outlined,
                              size: 18,
                              color: _selectedSubTab == 1 ? Colors.white : Colors.grey.shade700,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'City (${widget.locations.length})',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: _selectedSubTab == 1 ? Colors.white : Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Search input field
            Container(
              width: double.infinity,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: _selectedSubTab == 0 ? 'Search state...' : 'Search city, state, or pin code...',
                  hintStyle: GoogleFonts.inter(fontSize: 13, color: Colors.grey),
                  prefixIcon: const Icon(Icons.search, size: 18, color: Colors.grey),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onChanged: (val) {
                  setState(() {
                    _searchQuery = val;
                  });
                },
              ),
            ),
            const SizedBox(height: 20),

            // Content List depending on active subtab
            Expanded(
              child: _selectedSubTab == 0
                  ? _buildStateTabContent(isDesktop)
                  : _buildCityTabContent(isDesktop),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_selectedSubTab == 0) {
            _showStateFormDialog();
          } else {
            _showCityFormDialog();
          }
        },
        backgroundColor: const Color(0xFF0F4C43),
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: const Icon(Icons.add, color: Colors.white, size: 20),
        label: Text(
          _selectedSubTab == 0 ? 'Add State' : 'Add City',
          style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _buildStateTabContent(bool isDesktop) {
    final states = _filteredStates;
    if (states.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.map_outlined, size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 8),
            Text('No states found.', style: GoogleFonts.inter(color: Colors.grey, fontSize: 13)),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: states.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final st = states[index];
        final cityCount = _getCityCountForState(st);

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.map_outlined, color: Color(0xFF0F4C43), size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      st,
                      style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 15, color: const Color(0xFF1E2D27)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$cityCount ${cityCount == 1 ? "city" : "cities"} registered',
                      style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.grey),
                    onPressed: () => _showStateFormDialog(oldState: st),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                    onPressed: () => _showDeleteStateConfirmDialog(st),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCityTabContent(bool isDesktop) {
    final list = _filteredCities;
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.location_off_outlined, size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 8),
            Text('No cities found.', style: GoogleFonts.inter(color: Colors.grey, fontSize: 13)),
          ],
        ),
      );
    }

    return isDesktop
        ? _buildLocationsTable(list)
        : _buildLocationsCardGrid(list);
  }

  Widget _buildLocationsTable(List<Map<String, dynamic>> list) {
    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, __) => const Divider(color: Color(0xFFEEEEEE), height: 1),
      itemBuilder: (context, idx) {
        final l = list[idx];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          child: Row(
            children: [
              const Icon(Icons.location_on, color: Color(0xFF0F4C43), size: 18),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Text(
                  l['city'] ?? '',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 14, color: const Color(0xFF1E2D27)),
                ),
              ),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      l['state'] ?? '',
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF0F4C43)),
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 1,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      l['pin'] ?? '',
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF475569), fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.grey),
                    onPressed: () => _showCityFormDialog(index: widget.locations.indexOf(l), loc: l),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                    onPressed: () => _showDeleteConfirmDialog(l),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLocationsCardGrid(List<Map<String, dynamic>> list) {
    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final l = list[index];
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F4F2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.location_on, color: Color(0xFF0F4C43), size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l['city'] ?? '',
                      style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 13, color: const Color(0xFF1E2D27)),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            l['state'] ?? '',
                            style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFF0F4C43)),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'PIN ${l['pin'] ?? ''}',
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF475569), fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 16, color: Colors.grey),
                    onPressed: () => _showCityFormDialog(index: widget.locations.indexOf(l), loc: l),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                    onPressed: () => _showDeleteConfirmDialog(l),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDialogField(TextEditingController controller, String label, IconData icon, {bool isNumber = false}) {
    return TextField(
      controller: controller,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1E2D27)),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.inter(fontSize: 13, color: Colors.grey.shade500),
        prefixIcon: Icon(icon, size: 18, color: Colors.grey.shade400),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey.shade100),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF0F4C43), width: 1.5),
        ),
        filled: true,
        fillColor: const Color(0xFFFAFAFA),
        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      ),
    );
  }
}
