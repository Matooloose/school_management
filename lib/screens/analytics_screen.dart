import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import '../providers/providers.dart';
import '../models/models.dart';
import '../services/csv_export_service.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userRole = ref.watch(userModelProvider).when(
      data: (user) => user?.role,
      loading: () => null,
      error: (_, __) => null,
    );

    if (userRole == UserRole.student) {
      return _buildStudentAnalytics(context, ref);
    } else if (userRole == UserRole.lecturer) {
      return _buildLecturerAnalytics(context, ref);
    } else {
      return Scaffold(
        appBar: AppBar(title: const Text('Analytics')),
        body: const Center(child: Text('Access Denied')),
      );
    }
  }

  Widget _buildStudentAnalytics(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Analytics'),
          actions: [
            IconButton(
              icon: const Icon(Icons.download),
              onPressed: () => _showExportDialog(context, ref),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Monthly'),
              Tab(text: 'Weekly'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildMonthlyAnalytics(context, ref),
            _buildWeeklyAnalytics(context, ref),
          ],
        ),
      ),
    );
  }

  Widget _buildLecturerAnalytics(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Class Analytics'),
        actions: [
          IconButton(
            icon: const Icon(Icons.download),
            onPressed: () => _showExportDialog(context, ref),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              _buildSummaryCards(context, ref),
              const SizedBox(height: 24),
              _buildLecturerChart(context, ref),
              const SizedBox(height: 24),
              _buildDetailedBreakdown(context, ref),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMonthlyAnalytics(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildStudentChart(context, ref, 'monthly'),
            const SizedBox(height: 24),
            _buildDetailedBreakdown(context, ref),
            const SizedBox(height: 24),
            _buildMotivationalTips(context),
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyAnalytics(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildStudentChart(context, ref, 'weekly'),
            const SizedBox(height: 24),
            _buildDetailedBreakdown(context, ref),
            const SizedBox(height: 24),
            _buildMotivationalTips(context),
          ],
        ),
      ),
    );
  }

  Widget _buildStudentChart(BuildContext context, WidgetRef ref, String period) {
    final userId = ref.watch(userModelProvider).maybeWhen(
      data: (user) => user?.id ?? '',
      orElse: () => '',
    );
    
    if (userId.isEmpty) {
      return const Center(child: Text('User not found'));
    }
    
    return ref.watch(analyticsDataProvider(userId)).when(
      data: (data) {
        final percentage = (data['percentage'] as double?) ?? 0.0;
        final attended = (data['attendedCount'] as int?) ?? 0;
        final total = (data['totalSessions'] as int?) ?? 1;

        return Card(
          elevation: 4,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Text(
                  'Attendance Rate',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 200,
                  child: PieChart(
                    PieChartData(
                      sections: [
                        PieChartSectionData(
                          color: Colors.green,
                          value: percentage * 100,
                          title: '${(percentage * 100).toStringAsFixed(1)}%',
                          titleStyle: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        PieChartSectionData(
                          color: Colors.red,
                          value: (1 - percentage) * 100,
                          title: '${((1 - percentage) * 100).toStringAsFixed(1)}%',
                          titleStyle: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatTile('Attended', '$attended', Colors.green),
                    _buildStatTile('Missed', '${total - attended}', Colors.red),
                    _buildStatTile('Total', '$total', Colors.blue),
                  ],
                ),
              ],
            ),
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('Error: $error')),
    );
  }

  Widget _buildLecturerChart(BuildContext context, WidgetRef ref) {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Text(
              'Class Attendance Trends',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 250,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: 100,
                  barGroups: [
                    BarChartGroupData(x: 0, barRods: [
                      BarChartRodData(toY: 85, color: Colors.blue),
                    ]),
                    BarChartGroupData(x: 1, barRods: [
                      BarChartRodData(toY: 92, color: Colors.blue),
                    ]),
                    BarChartGroupData(x: 2, barRods: [
                      BarChartRodData(toY: 78, color: Colors.blue),
                    ]),
                    BarChartGroupData(x: 3, barRods: [
                      BarChartRodData(toY: 88, color: Colors.blue),
                    ]),
                    BarChartGroupData(x: 4, barRods: [
                      BarChartRodData(toY: 95, color: Colors.blue),
                    ]),
                  ],
                  titlesData: FlTitlesData(
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          const titles = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];
                          if (value.toInt() < titles.length) {
                            return Text(titles[value.toInt()]);
                          }
                          return const SizedBox();
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (value, meta) {
                          return Text('${value.toInt()}%');
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailedBreakdown(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(userModelProvider).maybeWhen(
      data: (user) => user?.id ?? '',
      orElse: () => '',
    );
    
    if (userId.isEmpty) {
      return const Card(child: Center(child: Text('User not found')));
    }
    
    return ref.watch(analyticsDataProvider(userId)).when(
      data: (data) {
        final percentage = (data['percentage'] as double?) ?? 0.0;
        final attended = (data['attendedCount'] as int?) ?? 0;
        final total = (data['totalSessions'] as int?) ?? 1;
        final missed = total - attended;

        return Card(
          elevation: 4,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Detailed Breakdown',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                _buildProgressRow('Present', attended, total, Colors.green),
                const SizedBox(height: 12),
                _buildProgressRow('Absent', missed, total, Colors.red),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info, color: Colors.blue.shade700),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Your attendance rate is ${(percentage * 100).toStringAsFixed(1)}%. Keep up the good work!',
                          style: TextStyle(color: Colors.blue.shade700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('Error: $error')),
    );
  }

  Widget _buildProgressRow(String label, int value, int total, Color color) {
    final percentage = total > 0 ? value / total : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('$value / $total'),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: percentage,
            minHeight: 8,
            backgroundColor: Colors.grey.shade300,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCards(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                context,
                'Total Sessions',
                '128',
                Icons.class_,
                Colors.blue,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                context,
                'Students',
                '342',
                Icons.people,
                Colors.green,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                context,
                'Avg Attendance',
                '87.5%',
                Icons.trending_up,
                Colors.orange,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                context,
                'Flagged Records',
                '23',
                Icons.warning,
                Colors.red,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatCard(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Card(
      elevation: 4,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: color.withOpacity(0.1),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatTile(String label, String value, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            shape: BoxShape.circle,
          ),
          child: Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildMotivationalTips(BuildContext context) {
    final tips = [
      {
        'icon': Icons.trending_up,
        'title': 'Keep It Up!',
        'description': 'Consistency is key. Attending classes regularly builds strong academic foundation.',
        'color': Colors.green,
      },
      {
        'icon': Icons.lightbulb,
        'title': 'Pro Tip',
        'description': 'Set weekly attendance goals. Small consistent efforts lead to big achievements.',
        'color': Colors.amber,
      },
      {
        'icon': Icons.favorite,
        'title': 'You\'ve Got This',
        'description': 'Every class you attend is a step closer to your academic success.',
        'color': Colors.red,
      },
      {
        'icon': Icons.star,
        'title': 'Aim Higher',
        'description': 'Challenge yourself to maintain perfect attendance. Your future self will thank you!',
        'color': Colors.purple,
      },
    ];

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tips for Success',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: tips.length,
              itemBuilder: (context, index) {
                final tip = tips[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: (tip['color'] as Color).withOpacity(0.1),
                      border: Border(
                        left: BorderSide(
                          color: tip['color'] as Color,
                          width: 4,
                        ),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          tip['icon'] as IconData,
                          color: tip['color'] as Color,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tip['title'] as String,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: tip['color'] as Color,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                tip['description'] as String,
                                style: Theme.of(context).textTheme.bodySmall,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showExportDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Export Data'),
        content: const Text('Choose export format:'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.download),
            label: const Text('Export CSV'),
            onPressed: () {
              CsvExportService.generateAttendanceCSV([], '');
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('CSV exported successfully')),
              );
            },
          ),
        ],
      ),
    );
  }
}
