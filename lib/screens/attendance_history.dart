import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/providers.dart';
import '../models/models.dart';
import 'package:intl/intl.dart';

class AttendanceHistory extends ConsumerStatefulWidget {
  const AttendanceHistory({super.key});

  @override
  ConsumerState<AttendanceHistory> createState() => _AttendanceHistoryState();
}

class _AttendanceHistoryState extends ConsumerState<AttendanceHistory> {
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userModelProvider).value;
    if (user == null) return const Scaffold(body: Center(child: Text('User not logged in')));

    final historyStream = ref.watch(firestoreServiceProvider).getStudentAttendance(user.id);

    return Scaffold(
      appBar: AppBar(title: const Text('My Attendance History')),
      body: StreamBuilder<List<AttendanceModel>>(
        stream: historyStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          
          final allRecords = snapshot.data ?? [];
          if (allRecords.isEmpty) {
            return const Center(child: Text('No attendance records yet.'));
          }

          // Filter logic
          List<AttendanceModel> filteredRecords = allRecords;
          
          // Get unique courses for filter
          final uniqueCourses = <String>{};
          for (var record in allRecords) {
            uniqueCourses.add(record.sessionId);
          }

          // Apply date filter
          if (_startDate != null) {
            filteredRecords = filteredRecords
                .where((r) => r.timestamp.isAfter(_startDate!))
                .toList();
          }
          if (_endDate != null) {
            filteredRecords = filteredRecords
                .where((r) => r.timestamp.isBefore(_endDate!.add(const Duration(days: 1))))
                .toList();
          }

          return Column(
            children: [
              // Filter Section
              Container(
                padding: const EdgeInsets.all(16),
                color: Theme.of(context).colorScheme.surface,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Filters',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _selectStartDate,
                            icon: const Icon(Icons.calendar_today),
                            label: Text(
                              _startDate == null
                                  ? 'From Date'
                                  : DateFormat('MMM dd').format(_startDate!),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _selectEndDate,
                            icon: const Icon(Icons.calendar_today),
                            label: Text(
                              _endDate == null
                                  ? 'To Date'
                                  : DateFormat('MMM dd').format(_endDate!),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_startDate != null || _endDate != null) ...[
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        onPressed: _clearFilters,
                        icon: const Icon(Icons.clear),
                        label: const Text('Clear Filters'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                        ),
                      ),
                    ]
                  ],
                ),
              ),
              // Records List
              Expanded(
                child: filteredRecords.isEmpty
                    ? Center(
                        child: Text(
                          'No records match your filters',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(20),
                        itemCount: filteredRecords.length,
                        itemBuilder: (context, index) {
                          final item = filteredRecords[index];
                          return Card(
                            elevation: 0,
                            color: Theme.of(context).colorScheme.surface,
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            child: ListTile(
                              leading: Icon(
                                item.isFlagged
                                    ? Icons.flag_rounded
                                    : Icons.calendar_today_rounded,
                                color: item.isFlagged
                                    ? Colors.orangeAccent
                                    : Colors.indigoAccent,
                              ),
                              title: Text('Session: ${item.sessionId.substring(0, 8)}...'),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(DateFormat('MMM dd, yyyy - HH:mm').format(item.timestamp)),
                                  if (item.isFlagged)
                                    Text(
                                      'Flagged: ${item.flagReason ?? 'Unknown'}',
                                      style: const TextStyle(
                                        color: Colors.orangeAccent,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                ],
                              ),
                              trailing: Icon(
                                item.isFlagged
                                    ? Icons.error_outline
                                    : Icons.check_circle_rounded,
                                color: item.isFlagged
                                    ? Colors.orangeAccent
                                    : Colors.greenAccent,
                              ),
                              onTap: () => _showRecordDetails(context, item),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _selectStartDate() async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: _startDate ?? DateTime.now().subtract(const Duration(days: 30)),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (pickedDate != null) {
      setState(() => _startDate = pickedDate);
    }
  }

  Future<void> _selectEndDate() async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: _endDate ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (pickedDate != null) {
      setState(() => _endDate = pickedDate);
    }
  }

  void _clearFilters() {
    setState(() {
      _startDate = null;
      _endDate = null;
    });
  }

  void _showRecordDetails(BuildContext context, AttendanceModel record) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Attendance Details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow('Session ID', record.sessionId),
            _detailRow('Student ID', record.studentId),
            _detailRow('Timestamp', DateFormat('MMM dd, yyyy - hh:mm a').format(record.timestamp)),
            _detailRow('Status', record.isFlagged ? 'Flagged' : 'Confirmed'),
            if (record.isFlagged)
              _detailRow('Reason', record.flagReason ?? 'N/A'),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 1,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              value,
              style: const TextStyle(fontSize: 12),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
