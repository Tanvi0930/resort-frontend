import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';

class OwnerDashboardView extends StatelessWidget {
  final List<Map<String, dynamic>> resorts;
  final List<Map<String, dynamic>> bookings;
  final List<Map<String, dynamic>> activities;
  final ValueChanged<int> onNavigate;

  const OwnerDashboardView({
    super.key,
    required this.resorts,
    required this.bookings,
    required this.activities,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 1200;
    final isTablet = width >= 768 && width < 1200;

    final totalResorts = resorts.length;
    int totalRooms = 0;
    for (var r in resorts) {
      totalRooms += (r['rooms'] as num? ?? 0).toInt();
    }
    final totalBookingsCount = bookings.length;

    double totalEarningsVal = 0.0;
    for (var b in bookings) {
      if (b['status'] == 'Confirmed' || b['status'] == 'Completed') {
        totalEarningsVal += (b['amount'] as num? ?? 0).toDouble();
      }
    }
    final displayEarnings =
        "₹${totalEarningsVal.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}";

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 16,
            alignment: WrapAlignment.spaceBetween,
            children: [
              const Text(
                'Overview of your resort performance',
                style: TextStyle(fontSize: 14, color: Colors.grey),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                ),
                child: Builder(builder: (context) {
                  final now = DateTime.now();
                  final weekAgo = now.subtract(const Duration(days: 6));
                  final months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
                  final label = '${weekAgo.day} ${months[weekAgo.month - 1]} ${weekAgo.year} - ${now.day} ${months[now.month - 1]} ${now.year}';
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.calendar_today_outlined, size: 14, color: Colors.grey),
                      const SizedBox(width: 8),
                      Text(
                        label,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E2D27)),
                      ),
                    ],
                  );
                }),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildStatsGrid(isDesktop, isTablet, totalResorts, totalRooms,
              totalBookingsCount, displayEarnings),
          const SizedBox(height: 24),
          _buildQuickActionsCard(),
          const SizedBox(height: 24),
          if (isDesktop) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: _buildBookingsOverviewCard()),
                const SizedBox(width: 20),
                Expanded(flex: 2, child: _buildBookingsByStatusCard()),
                const SizedBox(width: 20),
                Expanded(flex: 2, child: _buildRecentBookingsCard()),
              ],
            ),
          ] else ...[
            _buildBookingsOverviewCard(),
            const SizedBox(height: 20),
            if (isTablet) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildBookingsByStatusCard()),
                  const SizedBox(width: 20),
                  Expanded(child: _buildRecentBookingsCard()),
                ],
              ),
            ] else ...[
              _buildBookingsByStatusCard(),
              const SizedBox(height: 20),
              _buildRecentBookingsCard(),
            ],
          ],
          const SizedBox(height: 24),
          if (isDesktop)
            _buildActivityLogCard()
          else
            _buildActivityLogCard(),
        ],
      ),
    );
  }

  Widget _buildStatsGrid(bool isDesktop, bool isTablet, int totalResorts,
      int totalRooms, int totalBookings, String totalEarnings) {
    final cards = [
      _StatCardData(
        title: 'My Resorts',
        value: '$totalResorts',
        icon: Icons.villa_outlined,
        color: const Color(0xFF0F4C43),
        bgColor: const Color(0xFFF0F4F2),
        subtitle: 'Total managed resorts',
      ),
      _StatCardData(
        title: 'Total Rooms',
        value: '$totalRooms',
        icon: Icons.bed_outlined,
        color: const Color(0xFF5A93E5),
        bgColor: const Color(0xFFEBF1FC),
        subtitle: 'Across all resorts',
      ),
      _StatCardData(
        title: 'Bookings',
        value: '$totalBookings',
        icon: Icons.calendar_today_outlined,
        color: const Color(0xFFE5A93C),
        bgColor: const Color(0xFFFDF3E3),
        subtitle: 'Total bookings received',
      ),
      _StatCardData(
        title: 'Revenue',
        value: totalEarnings,
        icon: Icons.currency_rupee_outlined,
        color: const Color(0xFF9C6FDE),
        bgColor: const Color(0xFFF3EDFB),
        subtitle: 'From confirmed bookings',
      ),
    ];

    if (isDesktop) {
      return Row(
        children: cards
            .map((c) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: _buildStatCard(c),
                )))
            .toList(),
      );
    } else {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: _buildStatCard(cards[0])),
              const SizedBox(width: 12),
              Expanded(child: _buildStatCard(cards[1])),
            ],
          ),
          const SizedBox(width: 12, height: 12),
          Row(
            children: [
              Expanded(child: _buildStatCard(cards[2])),
              const SizedBox(width: 12),
              Expanded(child: _buildStatCard(cards[3])),
            ],
          ),
        ],
      );
    }
  }

  Widget _buildStatCard(_StatCardData data) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: data.bgColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(data.icon, color: data.color, size: 20),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF9),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF0F9D94).withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.trending_up, size: 11, color: Color(0xFF0F9D94)),
                    const SizedBox(width: 2),
                    Text(
                      'Live',
                      style: GoogleFonts.inter(
                        fontSize: 9.5,
                        color: const Color(0xFF0F9D94),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              data.value,
              style: GoogleFonts.inter(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF0F172A),
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            data.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            data.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  /// Builds monthly booking counts for the last 6 months from real bookings data.
  List<FlSpot> _buildMonthlySpots() {
    final now = DateTime.now();
    final counts = List<double>.filled(6, 0);
    for (var b in bookings) {
      final raw = (b['date'] ?? '').toString();
      if (raw.isEmpty) continue;
      try {
        final date = DateTime.tryParse(raw);
        if (date == null) continue;
        for (int i = 0; i < 6; i++) {
          final target = DateTime(now.year, now.month - (5 - i));
          if (date.year == target.year && date.month == target.month) {
            counts[i]++;
            break;
          }
        }
      } catch (_) {}
    }
    return List.generate(6, (i) => FlSpot(i.toDouble(), counts[i]));
  }

  /// Returns the last 6 month abbreviations ending at current month.
  List<String> _buildMonthLabels() {
    final now = DateTime.now();
    const abbr = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return List.generate(6, (i) {
      final month = (now.month - (5 - i) - 1) % 12;
      return abbr[month < 0 ? month + 12 : month];
    });
  }

  Widget _buildBookingsOverviewCard() {
    final spots = _buildMonthlySpots();
    final monthLabels = _buildMonthLabels();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Booking Overview',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E2D27))),
          const SizedBox(height: 4),
          const Text('Monthly booking trends',
              style: TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 20),
          SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: Colors.grey.withValues(alpha: 0.1),
                    strokeWidth: 1,
                  ),
                ),
                titlesData: FlTitlesData(
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx >= 0 && idx < monthLabels.length) {
                          return Text(monthLabels[idx],
                              style: const TextStyle(
                                  fontSize: 10, color: Colors.grey));
                        }
                        return const SizedBox();
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      getTitlesWidget: (value, meta) => Text(
                          '${value.toInt()}',
                          style:
                              const TextStyle(fontSize: 10, color: Colors.grey)),
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    color: const Color(0xFF0F4C43),
                    barWidth: 3,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: const Color(0xFF0F4C43).withValues(alpha: 0.1),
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

  Widget _buildBookingsByStatusCard() {
    final total = bookings.length;
    final confirmed = bookings.where((b) => b['status'] == 'Confirmed' || b['status'] == 'Completed').length;
    final pending = bookings.where((b) => b['status'] == 'Pending').length;
    final cancelled = bookings.where((b) => b['status'] == 'Cancelled').length;

    double confirmedPct = total > 0 ? (confirmed / total * 100) : 0;
    double pendingPct   = total > 0 ? (pending   / total * 100) : 0;
    double cancelledPct = total > 0 ? (cancelled / total * 100) : 0;

    // Ensure pie chart always has something to show when no data
    final hasData = total > 0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Status Breakdown',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E2D27))),
          const SizedBox(height: 4),
          const Text('Bookings by status',
              style: TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 20),
          SizedBox(
            height: 160,
            child: hasData
                ? PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 40,
                      sections: [
                        if (confirmed > 0)
                          PieChartSectionData(
                              value: confirmedPct,
                              title: '${confirmedPct.toStringAsFixed(0)}%',
                              color: const Color(0xFF0F4C43),
                              radius: 50,
                              titleStyle: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white)),
                        if (pending > 0)
                          PieChartSectionData(
                              value: pendingPct,
                              title: '${pendingPct.toStringAsFixed(0)}%',
                              color: const Color(0xFFE5A93C),
                              radius: 50,
                              titleStyle: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white)),
                        if (cancelled > 0)
                          PieChartSectionData(
                              value: cancelledPct,
                              title: '${cancelledPct.toStringAsFixed(0)}%',
                              color: const Color(0xFFE57373),
                              radius: 50,
                              titleStyle: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white)),
                      ],
                    ),
                  )
                : const Center(
                    child: Text('No bookings yet',
                        style: TextStyle(color: Colors.grey, fontSize: 13)),
                  ),
          ),
          const SizedBox(height: 16),
          _buildLegend('Confirmed', const Color(0xFF0F4C43)),
          _buildLegend('Pending', const Color(0xFFE5A93C)),
          _buildLegend('Cancelled', const Color(0xFFE57373)),
        ],
      ),
    );
  }

  Widget _buildLegend(String label, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text(label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF1E2D27))),
        ],
      ),
    );
  }

  Widget _buildRecentBookingsCard() {
    final recent = bookings.take(4).toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Recent Bookings',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E2D27))),
          const SizedBox(height: 4),
          const Text('Latest guest reservations',
              style: TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 16),
          if (recent.isEmpty)
            const Text('No bookings yet',
                style: TextStyle(color: Colors.grey, fontSize: 13))
          else
            ...recent.map((b) => _buildBookingRow({
                  'guest': b['guestName'] ?? 'Guest',
                  'status': b['status'] ?? 'Pending',
                  'amount': '₹${(b['amount'] as num? ?? 0).toInt()}',
                })),
        ],
      ),
    );
  }

  Widget _buildBookingRow(Map<String, dynamic> b) {
    Color statusColor;
    Color statusBg;
    switch (b['status']) {
      case 'Confirmed':
      case 'Completed':
        statusColor = const Color(0xFF0F4C43);
        statusBg = const Color(0xFFF0F4F2);
        break;
      case 'Pending':
        statusColor = const Color(0xFFE5A93C);
        statusBg = const Color(0xFFFDF3E3);
        break;
      default:
        statusColor = const Color(0xFFE57373);
        statusBg = const Color(0xFFFDECEA);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 16,
            backgroundColor: Color(0xFFF0F4F2),
            child: Icon(Icons.person_outline,
                size: 16, color: Color(0xFF0F4C43)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(b['guest'],
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E2D27))),
                Text(b['amount'],
                    style:
                        const TextStyle(fontSize: 11, color: Colors.grey)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: statusBg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(b['status'],
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: statusColor)),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionsCard() {
    final actions = [
      {
        'icon': Icons.location_on_rounded,
        'label': 'Locations',
        'index': 1,
        'color': const Color(0xFF166534),
        'bg': const Color(0xFFF0FDF4),
      },
      {
        'icon': Icons.book_online_rounded,
        'label': 'Bookings',
        'index': 2,
        'color': const Color(0xFF0284C7),
        'bg': const Color(0xFFE0F2FE),
      },
      {
        'icon': Icons.villa_rounded,
        'label': 'Resort Details',
        'index': 3,
        'color': const Color(0xFFD97706),
        'bg': const Color(0xFFFEF3C7),
      },
      {
        'icon': Icons.photo_library_rounded,
        'label': 'Photo Gallery',
        'index': 4,
        'color': const Color(0xFF4F46E5),
        'bg': const Color(0xFFEEF2FF),
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick Actions',
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: actions.map((act) {
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _buildQuickActionBtn(
                  act['icon'] as IconData,
                  act['label'] as String,
                  act['color'] as Color,
                  act['bg'] as Color,
                  () => onNavigate(act['index'] as int),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildQuickActionBtn(IconData icon, String label, Color color, Color bg, VoidCallback onTap) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.2), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.08),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(14),
              hoverColor: color.withValues(alpha: 0.1),
              splashColor: color.withValues(alpha: 0.15),
              child: Center(
                child: Icon(icon, color: color, size: 24),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }

  Widget _buildActivityLogCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Activity Log',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E2D27))),
          const SizedBox(height: 4),
          const Text('Recent actions on your account',
              style: TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 16),
          if (activities.isEmpty)
            const Text('No recent activity',
                style: TextStyle(color: Colors.grey, fontSize: 13))
          else
            ...activities.take(6).map((a) => _buildActivityItem(a)),
        ],
      ),
    );
  }

  Widget _buildActivityItem(Map<String, dynamic> a) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: (a['color'] as Color).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(a['icon'] as IconData,
                size: 16, color: a['color'] as Color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a['title'] as String,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF1E2D27))),
                const SizedBox(height: 2),
                Text(a['time'] as String,
                    style:
                        const TextStyle(fontSize: 10, color: Colors.grey)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCardData {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final Color bgColor;
  final String subtitle;

  _StatCardData({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.subtitle,
  });
}
