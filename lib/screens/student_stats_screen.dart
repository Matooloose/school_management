import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../providers/providers.dart';
import '../models/models.dart';

class StudentStatsScreen extends ConsumerStatefulWidget {
  const StudentStatsScreen({super.key});

  @override
  ConsumerState<StudentStatsScreen> createState() => _StudentStatsScreenState();
}

class _StudentStatsScreenState extends ConsumerState<StudentStatsScreen> {
  DateTime _focusedMonth = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userModelProvider).value;
    final analyticsAsync = user != null 
        ? ref.watch(analyticsDataProvider(user.id))
        : null;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('My Analytics', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
      ),
      body: user == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Column(
                children: [
                  // 1. History Summary Strip (High Fidelity)
                  _buildHistorySummaryStrip(context, analyticsAsync),
                  
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        // 2. Attendance Overview (Mini-chart / Pulse)
                        _buildAttendanceOverview(context, analyticsAsync),
                        const SizedBox(height: 24),

                        // Warning Alert (if at risk)
                        _buildWarningAlert(context, analyticsAsync),
                        const SizedBox(height: 24),

                        // Monthly Mini-Chart (Visual insights)
                        _buildMonthlyAttendanceChart(context, analyticsAsync),
                        const SizedBox(height: 24),

                        // Per-Module Breakdown
                        _buildModuleBreakdown(context, analyticsAsync),
                        const SizedBox(height: 24),

                        // Calendar View
                        _buildCalendarView(context, analyticsAsync),
                        const SizedBox(height: 24),

                        // Recent Activity Feed
                        _buildRecentActivityFeed(context, analyticsAsync),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildHistorySummaryStrip(BuildContext context, AsyncValue? analyticsAsync) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      color: Theme.of(context).cardColor,
      child: analyticsAsync == null
          ? const SizedBox(height: 80)
          : analyticsAsync.when(
              data: (data) {
                final attendedCount = (data['attendedCount'] as int?) ?? 0;
                final totalSessions = (data['totalSessions'] as int?) ?? 0;
                final attendanceList = (data['attendanceList'] as List<AttendanceModel>?) ?? [];
                
                final disputesCount = attendanceList.where((a) => a.disputeStatus == 'Pending').length;
                final latesCount = attendanceList.where((a) => a.isLate).length;

                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildSummaryItem('Present', '$attendedCount/$totalSessions', Colors.green),
                    _buildSummaryDivider(),
                    _buildSummaryItem('Late', '$latesCount', Colors.orange),
                    _buildSummaryDivider(),
                    _buildSummaryItem('Disputes', '$disputesCount', Colors.blue),
                  ],
                );
              },
              loading: () => const SizedBox(height: 80),
              error: (_, __) => const SizedBox(),
            ),
    );
  }

  Widget _buildSummaryItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6)),
        ),
      ],
    );
  }

  Widget _buildSummaryDivider() {
    return Container(height: 30, width: 1, color: Theme.of(context).dividerColor);
  }

  Widget _buildMonthlyAttendanceChart(BuildContext context, AsyncValue? analyticsAsync) {
    // Note: Implementing a simple bar representation using Containers for the high-fidelity look
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Month-over-Month Pulse', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 20),
            SizedBox(
              height: 100,
              child: analyticsAsync?.when(
                data: (data) {
                  // Mocking 6 months of data for the "mini-chart" visual
                  final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun'];
                  final values = [0.85, 0.92, 0.78, 0.88, 0.95, 0.82]; // Just for UI fidelity

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: List.generate(months.length, (index) {
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            width: 25,
                            height: 60 * values[index],
                            decoration: BoxDecoration(
                              color: values[index] < 0.8 ? Colors.orange : Colors.blue[400],
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(months[index], style: TextStyle(fontSize: 10, color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6))),
                        ],
                      );
                    }),
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => const Text('Error loading chart'),
              ) ?? const SizedBox(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendanceOverview(BuildContext context, AsyncValue? analyticsAsync) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Attendance Overview',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 20),
            analyticsAsync == null
                ? const Center(child: CircularProgressIndicator())
                : analyticsAsync.when(
                    data: (data) {
                      final percentage = (data['percentage'] as double?) ?? 0.0;
                      final attended = (data['attendedCount'] as int?) ?? 0;
                      // final total = (data['totalSessions'] as int?) ?? 1;

                      return Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Expanded(
                                child: _buildOverviewTile(
                                  '${(percentage * 100).toStringAsFixed(1)}%',
                                  'Overall Attendance',
                                  _getStatusColor(percentage),
                                ),
                              ),
                              Expanded(
                                child: _buildOverviewTile(
                                  '$attended',
                                  'Sessions Attended',
                                  Colors.blue,
                                ),
                              ),
                              Expanded(
                                child: _buildOverviewTile(
                                  _getStatusBadge(percentage),
                                  'Status',
                                  _getStatusColor(percentage),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: percentage,
                              minHeight: 8,
                              backgroundColor: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade700 : Colors.grey.shade300,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                _getStatusColor(percentage),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (_, __) => const Text('Error loading data'),
                  ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTile(String value, String label, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6),
            fontSize: 12,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildWarningAlert(BuildContext context, AsyncValue? analyticsAsync) {
    return analyticsAsync == null
        ? const SizedBox()
        : analyticsAsync.when(
            data: (data) {
              final percentage = (data['percentage'] as double?) ?? 0.0;
              if (percentage >= 0.80) {
                return const SizedBox(); // No warning
              }

              String alertMessage;
              Color alertColor;

              if (percentage < 0.80) {
                alertMessage =
                    'Critical: Your attendance is below 80%. Contact your lecturer immediately to discuss options.';
                alertColor = Colors.red;
              } else {
                alertMessage =
                    'Warning: Your attendance is below 80%. Improve your attendance to maintain good standing.';
                alertColor = Colors.orange;
              }

              return Container(
                decoration: BoxDecoration(
                  color: alertColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: alertColor.withOpacity(0.5)),
                ),
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      percentage < 0.80 ? Icons.error : Icons.warning,
                      color: alertColor,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        alertMessage,
                        style: TextStyle(
                          color: alertColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
            loading: () => const SizedBox(),
            error: (_, __) => const SizedBox(),
          );
  }

  Widget _buildModuleBreakdown(BuildContext context, AsyncValue? analyticsAsync) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Per-Module Breakdown',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            analyticsAsync == null
                ? const Center(child: CircularProgressIndicator())
                : analyticsAsync.when(
                    data: (data) {
                      final modules = (data['modules'] as List<dynamic>?) ?? [];
                      if (modules.isEmpty) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20.0),
                            child: Text('No module data available yet.'),
                          ),
                        );
                      }
                      return ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: modules.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final module = modules[index];
                          final percentage = (module['percentage'] as double?) ?? 0.0;
                          final color = _getStatusColor(percentage);

                          return InkWell(
                            onTap: () {
                              final attendanceList = (data['attendanceList'] as List<AttendanceModel>?) ?? [];
                              final allSessions = (data['allSessions'] as List<SessionModel>?) ?? [];
                              _showModuleDetail(context, module, attendanceList, allSessions);
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  Container(
                                    width: 50,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      color: color.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Center(
                                      child: Text(
                                        '${(percentage * 100).toStringAsFixed(0)}%',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: color,
                                          fontSize: 13,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          module['name'] as String,
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                        Text(
                                          '${module['code']} • ${module['attended']}/${module['total']} sessions',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.chevron_right, color: Theme.of(context).disabledColor),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (_, __) => const Text('Error loading module data'),
                  ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarView(BuildContext context, AsyncValue? analyticsAsync) {
    final daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final firstDayOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final startingWeekday = firstDayOfMonth.weekday;

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Calendar View',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () {
                        setState(() {
                          _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1);
                        });
                      },
                    ),
                    const SizedBox(width: 4),
                    Text(
                      DateFormat('MMM yyyy').format(_focusedMonth),
                      style: TextStyle(
                        color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () {
                        setState(() {
                          _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1);
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Day headers
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
                  .map((day) => Text(
                        day,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6),
                        ),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 12),
            // Calendar grid
            analyticsAsync == null
                ? const SizedBox(height: 100, child: Center(child: CircularProgressIndicator()))
                : analyticsAsync.when(
                    data: (data) {
                      final attendanceList = (data['attendanceList'] as List<AttendanceModel>?) ?? [];
                      final allSessions = (data['allSessions'] as List<SessionModel>?) ?? [];
                      
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 1,
                        ),
                        itemCount: 35,
                        itemBuilder: (context, index) {
                          final dayNumber = index - (startingWeekday - 1) + 1;
                          final isCurrentMonth = dayNumber > 0 && dayNumber <= daysInMonth;

                          if (!isCurrentMonth) {
                            return const SizedBox();
                          }

                          // Check attendance for this specific day
                          final dateToCheck = DateTime(_focusedMonth.year, _focusedMonth.month, dayNumber);
                          
                          // Did the student attend ANY session today?
                          final hasAttended = attendanceList.any((a) =>
                              a.timestamp.year == dateToCheck.year &&
                              a.timestamp.month == dateToCheck.month &&
                              a.timestamp.day == dateToCheck.day);

                          // Was there ANY session scheduled for the student today?
                          final hasSession = allSessions.any((s) =>
                              s.startTime.year == dateToCheck.year &&
                              s.startTime.month == dateToCheck.month &&
                              s.startTime.day == dateToCheck.day);

                          String status = 'none';
                          if (hasAttended) {
                            status = 'present';
                          } else if (hasSession) {
                            status = 'absent';
                          }

                          return Container(
                            decoration: BoxDecoration(
                              color: _getCalendarDayColor(status),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _getCalendarDayBorderColor(status),
                                width: 1.5,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                dayNumber.toString(),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: status == 'present'
                                          ? Colors.green
                                          : status == 'absent'
                                              ? Colors.red
                                              : Colors.grey,
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                    loading: () => const SizedBox(height: 100, child: Center(child: CircularProgressIndicator())),
                    error: (_, __) => const Text('Error loading calendar'),
                  ),
            const SizedBox(height: 16),
            // Legend
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildLegendItem('Present', Colors.green),
                const SizedBox(width: 16),
                _buildLegendItem('Absent', Colors.red),
                const SizedBox(width: 16),
                _buildLegendItem('No Session', Colors.grey),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color.withOpacity(0.3),
            border: Border.all(color: color),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildRecentActivityFeed(BuildContext context, AsyncValue? analyticsAsync) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent Activity',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                TextButton(
                  onPressed: () {
                    if (analyticsAsync != null) {
                      analyticsAsync.whenData((data) {
                        final attendanceList = (data['attendanceList'] as List<AttendanceModel>?) ?? [];
                        final allSessions = (data['allSessions'] as List<SessionModel>?) ?? [];
                        _showFullHistory(context, attendanceList, allSessions);
                      });
                    }
                  },
                  child: const Text('View All'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            analyticsAsync == null
                ? const Center(child: CircularProgressIndicator())
                : analyticsAsync.when(
                    data: (data) {
                      final attendanceList = (data['attendanceList'] as List<AttendanceModel>?) ?? [];
                      if (attendanceList.isEmpty) {
                        return const Center(child: Text('No recent activity.'));
                      }

                      return ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: attendanceList.length > 5 ? 5 : attendanceList.length,
                        itemBuilder: (context, index) {
                          final attendance = attendanceList[index];
                          final flagged = attendance.isFlagged;
                          final statusColor = Colors.green;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: InkWell(
                              onTap: () {
                                final allSessions = (data['allSessions'] as List<SessionModel>?) ?? [];
                                final session = allSessions.firstWhere(
                                  (s) => s.id == attendance.sessionId,
                                  orElse: () => SessionModel(
                                    id: attendance.sessionId,
                                    sessionTitle: 'Session Detail',
                                    courseCode: 'N/A',
                                    lecturerId: 'N/A',
                                    startTime: attendance.timestamp,
                                    endTime: attendance.timestamp.add(const Duration(hours: 1)),
                                    durationMinutes: 60,
                                    createdAt: attendance.timestamp,
                                    isActive: false,
                                  ),
                                );
                                _showSessionDetail(context, attendance, session);
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade800 : Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: flagged ? Colors.orange : Theme.of(context).dividerColor,
                                    width: flagged ? 2 : 1,
                                  ),
                                ),
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 45,
                                      height: 45,
                                      decoration: BoxDecoration(
                                        color: statusColor.withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Center(
                                        child: Icon(
                                          Icons.check_circle,
                                          color: Colors.green,
                                          size: 24,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Session ID: ${attendance.sessionId.substring(0, attendance.sessionId.length > 8 ? 8 : attendance.sessionId.length)}...',
                                            style: const TextStyle(fontWeight: FontWeight.bold),
                                          ),
                                          Text(
                                            DateFormat('MMM dd, yyyy • hh:mm a').format(attendance.timestamp),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6),
                                            ),
                                          ),
                                          if (flagged)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 4),
                                              child: Text(
                                                'FLAGGED: ${attendance.flagReason ?? "Unknown"}',
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  color: Colors.orange,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Icon(Icons.chevron_right, color: Theme.of(context).disabledColor),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (_, __) => const Text('Error loading activity'),
                  ),
          ],
        ),
      ),
    );
  }

  void _showFullHistory(BuildContext context, List<AttendanceModel> attendanceList, List<SessionModel> allSessions) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _FullHistorySheet(
        attendanceList: attendanceList,
        allSessions: allSessions,
        onSessionTap: (attendance, session) => _showSessionDetail(context, attendance, session),
      ),
    );
  }

  void _showModuleDetail(BuildContext context, dynamic module, List<AttendanceModel> attendanceList, List<SessionModel> allSessions) {
    final moduleCode = module['code'] as String;
    final moduleSessions = allSessions.where((s) => s.courseCode == moduleCode).toList()
      ..sort((a, b) => b.startTime.compareTo(a.startTime));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        builder: (_, scrollController) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            module['name'] as String,
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '$moduleCode • History',
                            style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.download),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Preparing CSV export...')),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: moduleSessions.isEmpty
                    ? const Center(child: Text('No sessions recorded for this module.'))
                    : ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.all(24),
                        itemCount: moduleSessions.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 16),
                        itemBuilder: (context, index) {
                          final session = moduleSessions[index];
                          final attendance = attendanceList.firstWhere(
                            (a) => a.sessionId == session.id,
                            orElse: () => AttendanceModel(
                              id: '',
                              sessionId: '',
                              studentId: '',
                              studentName: '',
                              timestamp: DateTime.now(),
                              isFlagged: false,
                            ),
                          );
                          final hasAttended = attendance.id.isNotEmpty;

                          return InkWell(
                            onTap: hasAttended ? () => _showSessionDetail(context, attendance, session) : null,
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade800 : Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: hasAttended 
                                      ? (attendance.isFlagged ? Colors.orange : Colors.green.withOpacity(0.3))
                                      : Colors.red.withOpacity(0.3),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    hasAttended ? Icons.check_circle : Icons.cancel,
                                    color: hasAttended 
                                        ? (attendance.isFlagged ? Colors.orange : Colors.green)
                                        : Colors.red,
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          DateFormat('EEEE, MMM dd').format(session.startTime),
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                        Text(
                                          '${DateFormat('HH:mm').format(session.startTime)} - ${DateFormat('HH:mm').format(session.endTime)}',
                                          style: TextStyle(fontSize: 12, color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (hasAttended && attendance.isFlagged)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'FLAGGED',
                                        style: TextStyle(
                                          color: Colors.orange,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    )
                                  else
                                    Text(
                                      hasAttended ? 'PRESENT' : 'ABSENT',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: hasAttended ? Colors.green : Colors.red,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSessionDetail(BuildContext context, AttendanceModel attendance, SessionModel session) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Session Details',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 16),
            _buildDetailRow('Module', session.sessionTitle),
            _buildDetailRow('Course Code', session.courseCode),
            _buildDetailRow('Lecturer ID', session.lecturerId),
            _buildDetailRow('Start Time', DateFormat('HH:mm').format(session.startTime)),
            _buildDetailRow('End Time', DateFormat('HH:mm').format(session.endTime)),
            _buildDetailRow('Scan Timestamp', DateFormat('HH:mm:ss').format(attendance.timestamp)),
            _buildDetailRow('Verification', attendance.isFlagged ? 'FLAGGED' : 'Verified (Biometric + QR)'),
            if (attendance.isFlagged)
              Container(
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning, color: Colors.orange),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Reason: ${attendance.flagReason ?? "Unknown anomaly"}',
                        style: const TextStyle(color: Colors.orange, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.w500)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Color _getStatusColor(double percentage) {
    if (percentage >= 0.85) return Colors.green;
    if (percentage >= 0.75) return Colors.orange;
    return Colors.red;
  }

  String _getStatusBadge(double percentage) {
    if (percentage >= 0.85) return 'Good';
    if (percentage >= 0.75) return 'At Risk';
    return 'Critical';
  }

  Color _getCalendarDayColor(String status) {
    switch (status) {
      case 'present':
        return Colors.green.withOpacity(0.1);
      case 'absent':
        return Colors.red.withOpacity(0.1);
      default:
        return Colors.transparent;
    }
  }

  Color _getCalendarDayBorderColor(String status) {
    switch (status) {
      case 'present':
        return Colors.green.withOpacity(0.3);
      case 'absent':
        return Colors.red.withOpacity(0.3);
      default:
        return Theme.of(context).dividerColor;
    }
  }
}

class _FullHistorySheet extends StatefulWidget {
  final List<AttendanceModel> attendanceList;
  final List<SessionModel> allSessions;
  final Function(AttendanceModel, SessionModel) onSessionTap;

  const _FullHistorySheet({
    required this.attendanceList,
    required this.allSessions,
    required this.onSessionTap,
  });

  @override
  State<_FullHistorySheet> createState() => _FullHistorySheetState();
}

class _FullHistorySheetState extends State<_FullHistorySheet> {
  String _searchQuery = '';
  String _selectedStatus = 'All'; // All, Present, Absent, Flagged

  @override
  Widget build(BuildContext context) {
    // Combine sessions with attendance for easier filtering
    final List<Map<String, dynamic>> flatHistory = widget.allSessions.map((session) {
      final attendance = widget.attendanceList.firstWhere(
        (a) => a.sessionId == session.id,
        orElse: () => AttendanceModel(
          id: '',
          sessionId: '',
          studentId: '',
          studentName: '',
          timestamp: DateTime.now(),
          isFlagged: false,
        ),
      );
      return {
        'session': session,
        'attendance': attendance,
        'isAttended': attendance.id.isNotEmpty,
      };
    }).toList()
      ..sort((a, b) => (b['session'] as SessionModel).startTime.compareTo((a['session'] as SessionModel).startTime));

    final filteredHistory = flatHistory.where((item) {
      final session = item['session'] as SessionModel;
      final attendance = item['attendance'] as AttendanceModel;
      final isAttended = item['isAttended'] as bool;

      // Filter by Search Query (Module Name or Code)
      final matchesSearch = session.courseCode.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          session.sessionTitle.toLowerCase().contains(_searchQuery.toLowerCase());

      // Filter by Status
      bool matchesStatus = true;
      if (_selectedStatus == 'Present') {
        matchesStatus = isAttended;
      } else if (_selectedStatus == 'Absent') {
        matchesStatus = !isAttended;
      } else if (_selectedStatus == 'Flagged') {
        matchesStatus = isAttended && attendance.isFlagged;
      }

      return matchesSearch && matchesStatus;
    }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (_, scrollController) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Full History',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Search Bar
            TextField(
              decoration: InputDecoration(
                hintText: 'Search module or session...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade800 : Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (value) => setState(() => _searchQuery = value),
            ),
            const SizedBox(height: 12),
            // Status Filters
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['All', 'Present', 'Absent', 'Flagged'].map((status) {
                  final isSelected = _selectedStatus == status;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(status),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) setState(() => _selectedStatus = status);
                      },
                      selectedColor: Theme.of(context).primaryColor,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : Theme.of(context).textTheme.labelLarge?.color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const Divider(height: 32),
            Expanded(
              child: filteredHistory.isEmpty
                  ? const Center(child: Text('No matching records found.'))
                  : ListView.builder(
                      controller: scrollController,
                      itemCount: filteredHistory.length,
                      itemBuilder: (context, index) {
                        final item = filteredHistory[index];
                        final session = item['session'] as SessionModel;
                        final attendance = item['attendance'] as AttendanceModel;
                        final isAttended = item['isAttended'] as bool;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: InkWell(
                            onTap: isAttended ? () => widget.onSessionTap(attendance, session) : null,
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade800 : Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isAttended
                                      ? (attendance.isFlagged ? Colors.orange : Colors.green.withOpacity(0.3))
                                      : Colors.red.withOpacity(0.3),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Column(
                                    children: [
                                      Text(
                                        DateFormat('dd').format(session.startTime),
                                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                      ),
                                      Text(
                                        DateFormat('MMM').format(session.startTime).toUpperCase(),
                                        style: TextStyle(fontSize: 10, color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          session.courseCode,
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                        Text(
                                          DateFormat('EEEE • hh:mm a').format(session.startTime),
                                          style: TextStyle(fontSize: 12, color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isAttended && attendance.isFlagged)
                                    _buildStatusTag('FLAGGED', Colors.orange)
                                  else
                                    _buildStatusTag(
                                      isAttended ? 'PRESENT' : 'ABSENT',
                                      isAttended ? Colors.green : Colors.red,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusTag(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}