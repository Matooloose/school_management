import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/providers.dart';
import '../models/models.dart';
import 'package:intl/intl.dart';

class AttendanceDashboard extends ConsumerWidget {
  final String sessionId;
  final String sessionTitle;

  const AttendanceDashboard({
    super.key, 
    required this.sessionId,
    required this.sessionTitle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attendanceStream = ref.watch(firestoreServiceProvider).getSessionAttendance(sessionId);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(sessionTitle, style: const TextStyle(fontSize: 18)),
            const Text('Real-time Monitoring', style: TextStyle(fontSize: 12, color: Colors.greenAccent)),
          ],
        ),
      ),
      body: StreamBuilder<List<AttendanceModel>>(
        stream: attendanceStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          final attendanceList = snapshot.data ?? [];

          return Column(
            children: [
              _buildStats(context, attendanceList),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  itemCount: attendanceList.length,
                  itemBuilder: (context, index) {
                    final item = attendanceList[index];
                    return _buildAttendanceTile(context, item);
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStats(BuildContext context, List<AttendanceModel> list) {
    final validScans = list.where((e) => !e.isFlagged).length;
    final flaggedScans = list.where((e) => e.isFlagged).length;

    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem('Total Students', validScans.toString(), Colors.indigoAccent),
          _buildStatItem('Anomalies', flaggedScans.toString(), Colors.orangeAccent),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: color)),
        Text(label, style: const TextStyle(color: Colors.grey)),
      ],
    );
  }

  Widget _buildAttendanceTile(BuildContext context, AttendanceModel item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: item.isFlagged ? Colors.orangeAccent : Colors.transparent,
          width: 1,
        ),
      ),
      child: ListTile(
        leading: Consumer(
          builder: (context, ref, child) {
            final studentAsync = ref.watch(userDataProvider(item.studentId));
            return studentAsync.when(
              data: (student) => CircleAvatar(
                backgroundColor: item.isFlagged ? Colors.orangeAccent : Theme.of(context).primaryColor.withValues(alpha: 0.1),
                backgroundImage: student?.profileImageUrl != null ? NetworkImage(student!.profileImageUrl!) : null,
                child: student?.profileImageUrl == null 
                  ? Text(item.studentName[0].toUpperCase(), style: TextStyle(color: item.isFlagged ? Colors.white : Theme.of(context).primaryColor, fontWeight: FontWeight.bold))
                  : null,
              ),
              loading: () => const CircleAvatar(child: CircularProgressIndicator(strokeWidth: 2)),
              error: (_, __) => CircleAvatar(child: Text(item.studentName[0])),
            );
          },
        ),
        title: Text(item.studentName, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(DateFormat('HH:mm:ss').format(item.timestamp)),
        trailing: item.isFlagged 
          ? const Tooltip(
              message: 'Potential Proxy/Duplicate Scan',
              child: Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent),
            )
          : const Icon(Icons.check_circle_outline, color: Colors.greenAccent),
      ),
    );
  }
}
