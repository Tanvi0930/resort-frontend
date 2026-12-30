import 'package:flutter/material.dart';

class AdminUsersView extends StatefulWidget {
  final List<Map<String, dynamic>> users;
  final List<Map<String, dynamic>> bookings; // Dynamic bookings list
  final ValueChanged<Map<String, dynamic>> onUserAdded;
  final Function(int, Map<String, dynamic>) onUserUpdated;
  final ValueChanged<int> onUserDeleted;

  const AdminUsersView({
    super.key,
    required this.users,
    required this.bookings,
    required this.onUserAdded,
    required this.onUserUpdated,
    required this.onUserDeleted,
  });

  @override
  State<AdminUsersView> createState() => _AdminUsersViewState();
}

class _AdminUsersViewState extends State<AdminUsersView> {
  String _searchQuery = '';
  String _statusFilter = 'All';
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  @override
  void dispose() {
    _searchFocus.unfocus();
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildStatChip(String label, String count, IconData icon, Color color, String filter) {
    final isSelected = _statusFilter == filter;
    return GestureDetector(
      onTap: () => setState(() => _statusFilter = filter),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(height: 4),
            Text(count, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
            Text(label, style: TextStyle(fontSize: 9, color: color.withValues(alpha: 0.7), fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> get _filteredUsers {
    List<Map<String, dynamic>> list = widget.users;
    if (_statusFilter != 'All') {
      list = list.where((u) => u['status'] == _statusFilter).toList();
    }
    if (_searchQuery.isEmpty) return list;
    return list.where((u) {
      final name = (u['name'] ?? '').toString().toLowerCase();
      final email = (u['email'] ?? '').toString().toLowerCase();
      final phone = (u['phone'] ?? '').toString().toLowerCase();
      final query = _searchQuery.toLowerCase();
      return name.contains(query) || email.contains(query) || phone.contains(query);
    }).toList();
  }

  // User History Dialog containing Live Logs & Bookings
  void _showUserHistoryDialog(Map<String, dynamic> user) {
    // Dynamically filter bookings for the selected guest
    final userBookings = widget.bookings
        .where((b) => b['guestName'].toString().toLowerCase() == user['name'].toString().toLowerCase())
        .toList();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Activity & Booking History: ${user['name']}',
            style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A1A1A)),
          ),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Booking History', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(color: const Color(0xFFFAF8F5), borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.all(12),
                    child: userBookings.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(child: Text('No bookings found for this user.', style: TextStyle(color: Colors.grey, fontSize: 12))),
                          )
                        : Column(
                            children: userBookings.map((b) {
                              final status = b['status'] ?? 'Pending';
                              return ListTile(
                                dense: true,
                                title: Text(b['resortName'] ?? 'Resort'),
                                subtitle: Text('Booking #${b['id']} • Amount: ₹${(b['amount'] as num).toInt()} • Date: ${b['date']}'),
                                trailing: Chip(
                                  label: Text(status, style: TextStyle(
                                    color: status == 'Confirmed' || status == 'Completed' ? Colors.green : Colors.red,
                                    fontSize: 9,
                                  )),
                                  backgroundColor: status == 'Confirmed' || status == 'Completed'
                                      ? const Color(0xFFEAEFF5)
                                      : const Color(0xFFFDECEA),
                                ),
                              );
                            }).toList(),
                          ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF112233)),
              child: const Text('Close', style: TextStyle(color: Colors.white)),
            )
          ],
        );
      },
    );
  }

  // Dialog to Add or Edit User
  void _showUserFormDialog({int? index, Map<String, dynamic>? user}) {
    final isEditing = index != null && user != null;
    final nameController = TextEditingController(text: isEditing ? user['name'] : '');
    final emailController = TextEditingController(text: isEditing ? user['email'] : '');
    final phoneController = TextEditingController(text: isEditing ? user['phone'] : '');
    String selectedUserType = isEditing ? (user['role'] ?? '1') : '1';
    String selectedStatus = isEditing ? user['status'] : 'Active';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Text(
                isEditing ? 'Edit User Details' : 'Add New User',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A1A1A)),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Name',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email Address',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: phoneController,
                      keyboardType: TextInputType.phone,
                      maxLength: 10,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number',
                        prefixIcon: Icon(Icons.phone_outlined),
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: selectedUserType,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'User Type / Role'),
                      items: const [
                        DropdownMenuItem(value: '1', child: Text('User')),
                        DropdownMenuItem(value: '2', child: Text('System Admin')),
                        DropdownMenuItem(value: '3', child: Text('Resort Host')),
                        DropdownMenuItem(value: '4', child: Text('Ticket Scanner')),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedUserType = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedStatus,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Status'),
                      items: ['Active', 'Suspended'].map((s) {
                        return DropdownMenuItem(value: s, child: Text(s));
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedStatus = val);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  onPressed: () {
                    final name = nameController.text.trim();
                    final email = emailController.text.trim();
                    final phone = phoneController.text.trim();

                    if (name.isEmpty || email.isEmpty || phone.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Please fill out all fields')),
                      );
                      return;
                    }

                    final data = {
                      'id': isEditing ? user['id'] : 'U${widget.users.length + 1}',
                      'name': name,
                      'email': email,
                      'phone': phone,
                      'role': selectedUserType,
                      'status': selectedStatus,
                      'joinDate': isEditing ? user['joinDate'] : _formattedToday(),
                    };

                    if (isEditing) {
                      final originalIndex = widget.users.indexOf(user);
                      widget.onUserUpdated(originalIndex, data);
                    } else {
                      widget.onUserAdded(data);
                    }

                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF112233),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: Text(
                    isEditing ? 'Save Changes' : 'Add User',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDeleteConfirmDialog(Map<String, dynamic> user) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete User Account', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to permanently delete the account of ${user['name']}? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              final originalIndex = widget.users.indexOf(user);
              widget.onUserDeleted(originalIndex);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _toggleUserSuspend(Map<String, dynamic> user) {
    final idx = widget.users.indexOf(user);
    if (idx != -1) {
      final updatedUser = Map<String, dynamic>.from(user);
      final newStatus = user['status'] == 'Active' ? 'Suspended' : 'Active';
      updatedUser['status'] = newStatus;
      widget.onUserUpdated(idx, updatedUser);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('User status updated to $newStatus')),
      );
    }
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

    final totalGuests = widget.users.length;
    final activeUsers = widget.users.where((u) => u['status'] == 'Active').length;
    final suspendedUsers = widget.users.where((u) => u['status'] == 'Suspended').length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Stats chips row
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF6C63FF).withValues(alpha: 0.3), width: 1.5,
                style: BorderStyle.solid),
            ),
            child: Row(
              children: [
                Expanded(child: _buildStatChip('Total Users', totalGuests.toString(), Icons.people_outline, const Color(0xFF243B53), 'All')),
                Container(width: 1, height: 32, color: Colors.grey.shade200),
                Expanded(child: _buildStatChip('Active', activeUsers.toString(), Icons.check_circle_outline, Colors.green.shade600, 'Active')),
                Container(width: 1, height: 32, color: Colors.grey.shade200),
                Expanded(child: _buildStatChip('Suspended', suspendedUsers.toString(), Icons.block_outlined, Colors.redAccent, 'Suspended')),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Search + Add User
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocus,
                    decoration: const InputDecoration(
                      hintText: 'Search user...',
                      hintStyle: TextStyle(fontSize: 13, color: Colors.grey),
                      prefixIcon: Icon(Icons.search, size: 18, color: Colors.grey),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 12),
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                onPressed: () => _showUserFormDialog(),
                icon: const Icon(Icons.add, size: 16, color: Colors.white),
                label: const Text('Add User', style: TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F2D27),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  elevation: 0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // User list
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF6C63FF).withValues(alpha: 0.3), width: 1.5),
            ),
            child: _filteredUsers.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.people_outline, size: 48, color: Colors.grey.shade300),
                          const SizedBox(height: 10),
                          const Text('No users found.', style: TextStyle(color: Colors.grey)),
                        ],
                      ),
                    ),
                  )
                : isDesktop
                    ? _buildUserTable()
                    : _buildUserCardList(),
          ),
        ],
      ),
    );
  }

  Widget _buildUserTable() {
    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SizedBox(
        width: double.infinity,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(const Color(0xFFFAF8F5)),
          horizontalMargin: 12,
          columnSpacing: 20,
          columns: const [
            DataColumn(label: Text('Name', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1A1A1A)))),
            DataColumn(label: Text('Email', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1A1A1A)))),
            DataColumn(label: Text('Phone', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1A1A1A)))),
            DataColumn(label: Text('Role', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1A1A1A)))),
            DataColumn(label: Text('Joined', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1A1A1A)))),
            DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1A1A1A)))),
            DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1A1A1A)))),
          ],
          rows: _filteredUsers.map((u) {
            final isActive = u['status'] == 'Active';
            return DataRow(
              cells: [
                DataCell(Row(
                  children: [
                    const CircleAvatar(
                      radius: 12,
                      backgroundColor: Color(0xFF112233),
                      child: Icon(Icons.person, size: 12, color: Colors.white),
                    ),
                    const SizedBox(width: 8),
                    Text(u['name'], style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ],
                )),
                DataCell(Text(u['email'], style: const TextStyle(fontSize: 13))),
                DataCell(Text(u['phone'], style: const TextStyle(fontSize: 13))),
                DataCell(Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getUserTypeColor(u['role']).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    _getRoleName(u['role']),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: _getUserTypeColor(u['role']),
                    ),
                  ),
                )),
                DataCell(Text(u['joinDate'], style: const TextStyle(fontSize: 13))),
                DataCell(Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isActive ? const Color(0xFFEAEFF5) : const Color(0xFFFDECEA),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    u['status'],
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isActive ? const Color(0xFF112233) : const Color(0xFFE57373),
                    ),
                  ),
                )),
                DataCell(Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.history_outlined, size: 18, color: Colors.blueAccent),
                      onPressed: () => _showUserHistoryDialog(u),
                      tooltip: 'View Booking & Activity Logs',
                    ),
                    IconButton(
                      icon: Icon(isActive ? Icons.lock_outline : Icons.lock_open, size: 18, color: Colors.orangeAccent),
                      onPressed: () => _toggleUserSuspend(u),
                      tooltip: isActive ? 'Suspend User' : 'Activate User',
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.grey),
                      onPressed: () => _showUserFormDialog(index: widget.users.indexOf(u), user: u),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                      onPressed: () => _showDeleteConfirmDialog(u),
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

  Widget _buildUserCardList() {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _filteredUsers.length,
      separatorBuilder: (_, __) => Divider(color: Colors.grey.shade100, height: 1),
      itemBuilder: (context, index) {
        final u = _filteredUsers[index];
        final isActive = u['status'] == 'Active';
        final statusColor = isActive ? Colors.green.shade600 : Colors.redAccent;
        final roleColor = _getUserTypeColor(u['role']);

        // Build initials from name
        final nameParts = (u['name'] as String).trim().split(' ');
        final initials = nameParts.length >= 2
            ? '${nameParts[0][0]}${nameParts[1][0]}'.toUpperCase()
            : nameParts[0].substring(0, nameParts[0].length.clamp(0, 2)).toUpperCase();

        return InkWell(
          onTap: () => _showUserDetailBottomSheet(u),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            child: Row(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: roleColor.withValues(alpha: 0.15),
                      child: Text(initials, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: roleColor)),
                    ),
                    Positioned(
                      bottom: 1,
                      right: 1,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(u['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1A1A1A))),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: roleColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(_getRoleName(u['role']), style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: roleColor)),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              u['phone'] ?? '',
                              style: const TextStyle(fontSize: 11, color: Colors.grey),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: Colors.grey.shade400, size: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showUserDetailBottomSheet(Map<String, dynamic> user) {
    final isActive = user['status'] == 'Active';
    final statusColor = isActive ? Colors.green.shade700 : Colors.redAccent;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      backgroundColor: Colors.white,
      builder: (context) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: _getUserTypeColor(user['role']).withValues(alpha: 0.12),
                    child: Icon(Icons.person, size: 28, color: _getUserTypeColor(user['role'])),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user['name'],
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1A1A1A),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: _getUserTypeColor(user['role']).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                _getRoleName(user['role']),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: _getUserTypeColor(user['role']),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: isActive ? const Color(0xFFF0F4F2) : const Color(0xFFFDECEA),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                user['status'] ?? 'Active',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: statusColor,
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
              const SizedBox(height: 24),
              const Divider(height: 1),
              const SizedBox(height: 20),
              _buildBottomSheetDetailRow(Icons.email_outlined, 'Email Address', user['email']),
              const SizedBox(height: 14),
              _buildBottomSheetDetailRow(Icons.phone_outlined, 'Phone Number', user['phone']),
              const SizedBox(height: 14),
              _buildBottomSheetDetailRow(Icons.calendar_today_outlined, 'Joined Date', user['joinDate']),
              const SizedBox(height: 28),
              const Text(
                'Admin Management Actions',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  _buildBottomSheetActionButton(
                    icon: Icons.history_outlined,
                    label: 'History',
                    color: Colors.blueAccent,
                    onTap: () {
                      Navigator.pop(context);
                      _showUserHistoryDialog(user);
                    },
                  ),
                  _buildBottomSheetActionButton(
                    icon: isActive ? Icons.lock_outline : Icons.lock_open,
                    label: isActive ? 'Suspend' : 'Activate',
                    color: Colors.orangeAccent,
                    onTap: () {
                      Navigator.pop(context);
                      _toggleUserSuspend(user);
                    },
                  ),
                  _buildBottomSheetActionButton(
                    icon: Icons.edit_outlined,
                    label: 'Edit',
                    color: Colors.grey,
                    onTap: () {
                      Navigator.pop(context);
                      _showUserFormDialog(index: widget.users.indexOf(user), user: user);
                    },
                  ),
                  _buildBottomSheetActionButton(
                    icon: Icons.delete_outline,
                    label: 'Delete',
                    color: Colors.redAccent,
                    onTap: () {
                      Navigator.pop(context);
                      _showDeleteConfirmDialog(user);
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBottomSheetDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade500),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF1A1A1A))),
          ],
        ),
      ],
    );
  }

  Widget _buildBottomSheetActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Container(
      width: (MediaQuery.of(context).size.width - 60) / 2, // 2 items per row
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 16, color: color),
        label: Text(label, style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.bold)),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 12),
          side: BorderSide(color: color.withValues(alpha: 0.3), width: 1),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  String _getRoleName(String? type) {
    switch (type) {
      case '1': return 'User';
      case '2': return 'System Admin';
      case '3': return 'Resort Host';
      case '4': return 'Ticket Scanner';
      default: return 'User';
    }
  }

  Color _getUserTypeColor(String? type) {
    switch (type) {
      case '1': return const Color(0xFF112233);
      case '2': return const Color(0xFF5A93E5);
      case '3': return const Color(0xFFE5A93C);
      case '4': return const Color(0xFFE57373);
      default: return Colors.grey;
    }
  }
}
