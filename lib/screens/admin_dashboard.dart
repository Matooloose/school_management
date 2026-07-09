import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/providers.dart';
import '../models/models.dart';
import 'package:intl/intl.dart';

class AdminDashboard extends ConsumerStatefulWidget {
  const AdminDashboard({super.key});

  @override
  ConsumerState<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends ConsumerState<AdminDashboard>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _filterType = 'all'; // all, flagged, duplicates, rapid_scans

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userModelProvider).value;

    if (user?.role != UserRole.admin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Dashboard')),
        body: const Center(
          child: Text('Access Denied: Admin privileges required'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.flag), text: 'Anomalies'),
            Tab(icon: Icon(Icons.people), text: 'Users'),
            Tab(icon: Icon(Icons.bar_chart), text: 'Analytics'),
            Tab(icon: Icon(Icons.settings), text: 'Settings'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildAnomaliesTab(),
          _buildUsersTab(),
          _buildAnalyticsTab(),
          _buildSettingsTab(),
        ],
      ),
    );
  }

  Widget _buildAnomaliesTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Filter Section
          TextField(
            decoration: InputDecoration(
              hintText: 'Search by student ID or name...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 16),
          // Filter Chips
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: const Text('All'),
                selected: _filterType == 'all',
                onSelected: (selected) => setState(() => _filterType = 'all'),
              ),
              FilterChip(
                label: const Text('Duplicates'),
                selected: _filterType == 'duplicates',
                onSelected: (selected) => setState(() => _filterType = 'duplicates'),
              ),
              FilterChip(
                label: const Text('Rapid Scans'),
                selected: _filterType == 'rapid_scans',
                onSelected: (selected) => setState(() => _filterType = 'rapid_scans'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Anomalies List
          _buildAnomalyCards(),
        ],
      ),
    );
  }

  Widget _buildAnomalyCards() {
    final anomalies = [
      {
        'id': 'STU001',
        'name': 'John Doe',
        'type': 'Duplicate Scan',
        'reason': 'Checked in twice to same session',
        'timestamp': DateTime.now().subtract(const Duration(hours: 2)),
        'sessionId': 'SES001',
      },
      {
        'id': 'STU002',
        'name': 'Jane Smith',
        'type': 'Rapid Scan',
        'reason': 'Multiple scan attempts within 30 seconds',
        'timestamp': DateTime.now().subtract(const Duration(hours: 5)),
        'sessionId': 'SES002',
      },
      {
        'id': 'STU003',
        'name': 'Mike Johnson',
        'type': 'Duplicate Scan',
        'reason': 'Checked in twice to same session',
        'timestamp': DateTime.now().subtract(const Duration(days: 1)),
        'sessionId': 'SES001',
      },
    ];

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: anomalies.length,
      itemBuilder: (context, index) {
        final anomaly = anomalies[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          color: Colors.red.withValues(alpha: 0.05),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.red.withValues(alpha: 0.3)),
          ),
          child: ExpansionTile(
            leading: CircleAvatar(
              backgroundColor: Colors.red.withValues(alpha: 0.1),
              child: const Icon(Icons.warning, color: Colors.red),
            ),
            title: Text(
              '${anomaly['name']} (${anomaly['id']})',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              anomaly['type'] as String,
              style: const TextStyle(color: Colors.red, fontSize: 12),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _anomalyDetailRow('Type', anomaly['type'] as String),
                    _anomalyDetailRow('Reason', anomaly['reason'] as String),
                    _anomalyDetailRow(
                      'Timestamp',
                      DateFormat('MMM dd, yyyy - hh:mm a').format(anomaly['timestamp'] as DateTime),
                    ),
                    _anomalyDetailRow('Session ID', anomaly['sessionId'] as String),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => _markAsResolved(anomaly['id'] as String),
                          icon: const Icon(Icons.check),
                          label: const Text('Resolve'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => _removeRecord(anomaly['id'] as String),
                          icon: const Icon(Icons.delete),
                          label: const Text('Remove'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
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
      },
    );
  }

  Widget _anomalyDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUsersTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'User Management',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          // Add User Button
          ElevatedButton.icon(
            onPressed: _showAddUserDialog,
            icon: const Icon(Icons.person_add),
            label: const Text('Add New User'),
          ),
          const SizedBox(height: 24),
          // Users List
          _buildUsersList(),
        ],
      ),
    );
  }

  Widget _buildUsersList() {
    final mockUsers = [
      {'id': 'STU001', 'name': 'John Doe', 'role': 'Student', 'email': 'john@school.edu'},
      {'id': 'STU002', 'name': 'Jane Smith', 'role': 'Student', 'email': 'jane@school.edu'},
      {'id': 'LEC001', 'name': 'Prof. Anderson', 'role': 'Lecturer', 'email': 'anderson@school.edu'},
    ];

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: mockUsers.length,
      itemBuilder: (context, index) {
        final user = mockUsers[index];
        return ListTile(
          leading: CircleAvatar(
            child: Text(user['name']!.substring(0, 1).toUpperCase()),
          ),
          title: Text(user['name'] as String),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(user['role'] as String),
              Text(user['email'] as String, style: const TextStyle(fontSize: 11)),
            ],
          ),
          trailing: PopupMenuButton(
            itemBuilder: (context) => [
              const PopupMenuItem(child: Text('Edit')),
              const PopupMenuItem(child: Text('Reset Password')),
              const PopupMenuItem(child: Text('Deactivate')),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAnalyticsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'System Analytics',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 24),
          // Stats Cards
          _buildStatsCard(
            'Total Users',
            '342',
            Icons.people,
            Colors.blue,
          ),
          const SizedBox(height: 12),
          _buildStatsCard(
            'Total Sessions',
            '128',
            Icons.calendar_today,
            Colors.green,
          ),
          const SizedBox(height: 12),
          _buildStatsCard(
            'Total Attendance Records',
            '1,245',
            Icons.check_circle,
            Colors.purple,
          ),
          const SizedBox(height: 12),
          _buildStatsCard(
            'Flagged Records',
            '23',
            Icons.flag,
            Colors.red,
          ),
          const SizedBox(height: 24),
          // Performance Metrics
          Text(
            'Performance Metrics',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          _buildMetricRow('Auth Success Rate', '98.5%', Colors.green),
          _buildMetricRow('Avg Response Time', '450ms', Colors.orange),
          _buildMetricRow('Fraud Detection Rate', '94.2%', Colors.blue),
        ],
      ),
    );
  }

  Widget _buildStatsCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey)),
              Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              value,
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'System Settings',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 24),
          _buildSettingsTile(
            'QR Code Validity Duration',
            '10 minutes',
            Icons.timer,
            () => _showEditSetting('QR Validity'),
          ),
          _buildSettingsTile(
            'Rapid Scan Detection Threshold',
            '30 seconds',
            Icons.speed,
            () => _showEditSetting('Rapid Scan Threshold'),
          ),
          _buildSettingsTile(
            'Minimum Attendance Percentage',
            '80%',
            Icons.percent,
            () => _showEditSetting('Min Attendance %'),
          ),
          _buildSettingsTile(
            'Daily Backup Schedule',
            '00:00 UTC',
            Icons.backup,
            () => _showEditSetting('Backup Time'),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _exportSystemLogs,
            icon: const Icon(Icons.download),
            label: const Text('Export System Logs'),
            style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsTile(
    String title,
    String value,
    IconData icon,
    VoidCallback onTap,
  ) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: const Icon(Icons.edit),
      onTap: onTap,
    );
  }

  void _markAsResolved(String studentId) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Marked $studentId as resolved')),
    );
  }

  void _removeRecord(String studentId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Record'),
        content: Text('Are you sure you want to remove the record for $studentId?'),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Record removed')),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  void _showAddUserDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New User'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: InputDecoration(
                labelText: 'Name',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              decoration: InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField(
              decoration: InputDecoration(
                labelText: 'Role',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              items: const [
                DropdownMenuItem(value: 'student', child: Text('Student')),
                DropdownMenuItem(value: 'lecturer', child: Text('Lecturer')),
              ],
              onChanged: (value) {},
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('User added successfully')),
              );
            },
            child: const Text('Add User'),
          ),
        ],
      ),
    );
  }

  void _showEditSetting(String setting) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Edit: $setting'),
        content: TextField(
          decoration: InputDecoration(
            hintText: 'Enter new value',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('$setting updated')),
              );
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  void _exportSystemLogs() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Exporting system logs... (File will be saved to Documents)')),
    );
  }
}
