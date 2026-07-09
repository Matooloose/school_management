import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/providers.dart';
import '../models/models.dart';
import 'qr_scan_screen.dart';
import 'attendance_history.dart';
import 'student_stats_screen.dart';
import 'chat_list_screen.dart';
import 'settings_screen.dart';
import 'package:local_auth/local_auth.dart';

class StudentHome extends ConsumerStatefulWidget {
  const StudentHome({super.key});

  @override
  ConsumerState<StudentHome> createState() => _StudentHomeState();
}

class _StudentHomeState extends ConsumerState<StudentHome> {
  int _currentIndex = 0;

  final List<Widget> _pages = [
    const StudentDashboardView(),
    const AttendanceHistory(),
    const StudentStatsScreen(),
    const ChatListScreen(),
    const SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.history_rounded), label: 'History'),
          BottomNavigationBarItem(icon: Icon(Icons.pie_chart_rounded), label: 'Stats'),
          BottomNavigationBarItem(icon: Icon(Icons.chat_rounded), label: 'Chat'),
          BottomNavigationBarItem(icon: Icon(Icons.settings_rounded), label: 'Settings'),
        ],
      ),
    );
  }
}

class ManualCodeDialog extends ConsumerStatefulWidget {
  final SessionModel session;
  final VoidCallback onSuccess;
  const ManualCodeDialog({super.key, required this.session, required this.onSuccess});

  @override
  ConsumerState<ManualCodeDialog> createState() => _ManualCodeDialogState();
}

class _ManualCodeDialogState extends ConsumerState<ManualCodeDialog> {
  final TextEditingController _codeController = TextEditingController();
  final LocalAuthentication auth = LocalAuthentication();
  bool _isProcessing = false;

  Future<void> _submitCode() async {
    final code = _codeController.text.trim();
    if (code.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a 6-digit code')),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final user = ref.read(userModelProvider).value;
      if (user == null) throw Exception('User not logged in');

      // 1. Authenticate only if biometrics are enabled in user settings
      if (user.biometricsEnabled) {
        final bool canCheckBiometrics = await auth.canCheckBiometrics;
        final bool isDeviceSupported = await auth.isDeviceSupported();

        if (canCheckBiometrics || isDeviceSupported) {
          final bool didAuthenticate = await auth.authenticate(
            localizedReason: 'Please authenticate to register attendance',
            options: const AuthenticationOptions(
              stickyAuth: true,
              biometricOnly: false, // Allow PIN/Pattern fallback if biometric fails
            ),
          );

          if (!didAuthenticate) {
            throw Exception('Authentication failed');
          }
        }
      }

      // 2. Code Verification
      // Compare entered code with the session's code
      if (code != widget.session.sessionCode) {
        throw Exception('Invalid access code. Please check with your lecturer.');
      }

      // 3. Record Attendance
      final attendance = AttendanceModel(
        id: '',
        sessionId: widget.session.id,
        studentId: user.id,
        studentName: user.name,
        timestamp: DateTime.now(),
      );

      await ref.read(firestoreServiceProvider).recordAttendance(attendance);

      if (mounted) {
        widget.onSuccess();
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is Exception ? e.toString().replaceAll('Exception: ', '') : e.toString()),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text('Manual Entry', textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Enter the 6-digit code displayed on the lecturer\'s screen.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _codeController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, letterSpacing: 8),
            decoration: InputDecoration(
              counterText: '',
              hintText: '000000',
              hintStyle: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.5)),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              filled: true,
              fillColor: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade800 : Colors.grey.shade50,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isProcessing ? null : _submitCode,
          child: _isProcessing 
            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) 
            : const Text('Submit Attendance'),
        ),
      ],
    );
  }
}

class StudentDashboardView extends ConsumerWidget {
  const StudentDashboardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(userModelProvider);
    
    return userAsync.when(
      data: (user) {
        if (user == null) {
          return const Scaffold(body: Center(child: Text('User session expired. Please log in again.')));
        }
        
        final analyticsAsync = ref.watch(analyticsDataProvider(user.id));

        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: AppBar(
            elevation: 0,
            title: Text(
              'Student Dashboard',
              style: TextStyle(color: Theme.of(context).appBarTheme.foregroundColor ?? Colors.black, fontWeight: FontWeight.bold, fontSize: 18),
            ),
            actions: [
              IconButton(
                icon: Icon(Icons.notifications_none_rounded, color: Theme.of(context).appBarTheme.foregroundColor ?? Colors.black),
                onPressed: () {},
              ),
              Padding(
                padding: const EdgeInsets.only(right: 16.0),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                  backgroundImage: user?.profileImageUrl != null ? NetworkImage(user!.profileImageUrl!) : null,
                  child: user?.profileImageUrl == null 
                    ? Text(user?.name[0].toUpperCase() ?? 'S', style: TextStyle(color: Theme.of(context).primaryColor, fontSize: 12))
                    : null,
                ),
              ),
            ],
          ),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Weekly Attendance Snapshot (High Fidelity)
                _buildWeeklySnapshot(context, analyticsAsync),

                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 2. Next Session Countdown Card
                      _buildNextSessionCard(context, ref),
                      const SizedBox(height: 24),

                      // 3. Status Overview
                      _buildAttendanceStatusCard(context, analyticsAsync),
                      const SizedBox(height: 24),

                      _buildScanButton(context),
                      const SizedBox(height: 32),

                      const Text(
                        'Lecturer Announcements',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: -0.5),
                      ),
                      const SizedBox(height: 12),
                      _buildAnnouncementsList(context, ref),

                      const SizedBox(height: 32),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Active Sessions',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: -0.5),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Theme.of(context).brightness == Brightness.dark ? Colors.green.withOpacity(0.15) : Colors.green[50],
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.sensors, color: Colors.green, size: 14),
                                SizedBox(width: 4),
                                Text('LIVE', style: TextStyle(color: Colors.green, fontSize: 10, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _buildActiveSessionsList(context, ref),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, s) => Scaffold(body: Center(child: Text('Error: $e'))),
    );
  }

  Widget _buildWeeklySnapshot(BuildContext context, AsyncValue analyticsAsync) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(32), bottomRight: Radius.circular(32)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Weekly Progress', style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color, fontSize: 13, fontWeight: FontWeight.w500)),
          const SizedBox(height: 16),
          SizedBox(
            height: 60,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(7, (index) {
                final days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                final isToday = index == DateTime.now().weekday - 1;
                // Mocking checkmarks for the weekly pulse
                final hasAttendance = index < DateTime.now().weekday; 

                return Column(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: hasAttendance ? Theme.of(context).primaryColor : Theme.of(context).disabledColor.withOpacity(0.2),
                        shape: BoxShape.circle,
                        border: isToday ? Border.all(color: Theme.of(context).primaryColor.withOpacity(0.3), width: 2) : null,
                      ),
                      child: Icon(
                        hasAttendance ? Icons.check : Icons.remove,
                        color: hasAttendance ? Colors.white : Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.5),
                        size: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(days[index], style: TextStyle(fontSize: 11, fontWeight: isToday ? FontWeight.bold : FontWeight.normal)),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNextSessionCard(BuildContext context, WidgetRef ref) {
    final sessionsAsync = ref.watch(activeSessionsProvider);
    
    return sessionsAsync.when(
      data: (sessions) {
        try {
          if (sessions.isEmpty) return const SizedBox();
          final next = sessions.first; // Simplified "next" logic

          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [Colors.blue[700]!, Colors.blue[500]!]),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: Colors.blue.withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 6))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                      child: const Text('NEXT SESSION', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                    ),
                    const Text('In 12 mins', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 16),
                Text(next.sessionTitle, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                Text(next.courseCode, style: TextStyle(color: Colors.white.withOpacity(0.8))),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Icon(Icons.location_on_rounded, color: Colors.white.withOpacity(0.8), size: 16),
                    const SizedBox(width: 4),
                    const Expanded(
                      child: Text(
                        'Lecture Hall C-12', 
                        style: TextStyle(color: Colors.white, fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      constraints: const BoxConstraints(maxWidth: 120),
                      child: ElevatedButton(
                        onPressed: () => _showSessionAttendanceOptions(context, next),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.blue[700],
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          elevation: 0,
                        ),
                        child: const Text('View Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        } catch (e) {
          return const SizedBox();
        }
      },
      loading: () => const SizedBox(),
      error: (_, __) => const SizedBox(),
    );
  }

  Widget _buildAnnouncementsList(BuildContext context, WidgetRef ref) {
    // Mocking for now, could be connected to common announcements provider
    return Container(
      height: 120,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _buildAnnouncementCard(context, 'Prof. Smith', 'Submission deadline extended for CS101 assignment.', Colors.orange),
          _buildAnnouncementCard(context, 'Dr. Miller', 'Room change for Tomorrow\'s session to Hall B.', Colors.blue),
        ],
      ),
    );
  }

  Widget _buildAnnouncementCard(BuildContext context, String author, String message, Color accentColor) {
    return Container(
      width: 260,
      margin: EdgeInsets.only(right: 12),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? accentColor.withOpacity(0.15) : accentColor.withOpacity(0.08), borderRadius: BorderRadius.circular(20), border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.2))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(radius: 8, backgroundColor: Theme.of(context).cardColor, child: Icon(Icons.person, size: 10)),
              SizedBox(width: 8),
              Text(author, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 8),
          Text(message, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: Theme.of(context).textTheme.bodyMedium?.color)),
        ],
      ),
    );
  }

  Widget _buildActiveSessionsList(BuildContext context, WidgetRef ref) {
    final sessionsAsync = ref.watch(activeSessionsProvider);
    return sessionsAsync.when(
      data: (sessions) {
        if (sessions.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text('No active classes right now.', style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6))),
            ),
          );
        }
        return SizedBox(
          child: ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: sessions.length,
            itemBuilder: (context, index) {
              try {
                final session = sessions[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(20), border: Border.all(color: Theme.of(context).dividerColor)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    leading: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? Colors.green.withOpacity(0.15) : Colors.green[50], shape: BoxShape.circle),
                      child: const Icon(Icons.qr_code_scanner_rounded, color: Colors.green),
                    ),
                    title: Text(session.sessionTitle, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(session.courseCode),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                    onTap: () => _showSessionAttendanceOptions(context, session),
                  ),
                );
              } catch (e) {
                return const SizedBox();
              }
            },
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, s) => Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text('Unable to load sessions', style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6))),
        ),
      ),
    );
  }

  void _showSessionAttendanceOptions(BuildContext context, SessionModel session) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                color: Theme.of(context).dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Text(
              session.sessionTitle,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            Text(session.courseCode, style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6))),
            const SizedBox(height: 32),
            _buildOptionTile(
              context,
              icon: Icons.qr_code_scanner_rounded,
              title: 'Scan QR Code',
              subtitle: 'Use your camera to scan the lecturer\'s code',
              color: Colors.greenAccent,
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const QRScanScreen()),
                );
              },
            ),
            const SizedBox(height: 16),
            _buildOptionTile(
              context,
              icon: Icons.keyboard_rounded,
              title: 'Enter Manual Code',
              subtitle: 'Type the 6-digit code shown by the lecturer',
              color: Colors.blueAccent,
              onTap: () {
                Navigator.pop(context);
                _showManualCodeDialog(context, session);
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showManualCodeDialog(BuildContext context, SessionModel session) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => ManualCodeDialog(
        session: session,
        onSuccess: () {
          // Use the original context (parent), not dialogContext
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✓ Attendance successfully recorded!'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 3),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAttendanceStatusCard(BuildContext context, AsyncValue<Map<String, dynamic>> analyticsAsync) {
    return analyticsAsync.when(
      data: (data) {
        final double percentage = (data['percentage'] as double?) ?? 0.0;
        final percentageDisplay = (percentage * 100).toStringAsFixed(1);
        
        Color statusColor;
        String statusLabel;
        IconData statusIcon;

        if (percentage >= 0.90) {
          statusColor = Colors.greenAccent;
          statusLabel = 'Excellent';
          statusIcon = Icons.thumb_up_rounded;
        } else if (percentage >= 0.80) {
          statusColor = Colors.amber;
          statusLabel = 'Good';
          statusIcon = Icons.info_rounded;
        } else {
          statusColor = Colors.redAccent;
          statusLabel = 'Warning';
          statusIcon = Icons.warning_rounded;
        }

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.1),
            border: Border.all(color: statusColor, width: 2),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Attendance Status',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$percentageDisplay%',
                          style: Theme.of(context).textTheme.displayMedium?.copyWith(
                            color: statusColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          statusLabel,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: statusColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    statusIcon,
                    size: 64,
                    color: statusColor,
                  ),
                ],
              ),
              if (percentage < 0.80) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Alert: Your attendance is below 80%. Attend more sessions to improve.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ]
            ],
          ),
        );
      },
      loading: () => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, s) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.redAccent.withValues(alpha: 0.1),
          border: Border.all(color: Colors.redAccent, width: 2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          'Unable to load attendance. Error: $e',
          style: const TextStyle(color: Colors.redAccent),
        ),
      ),
    );
  }

  Widget _buildScanButton(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 180,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: Theme.of(context).primaryColor.withValues(alpha: 0.5), width: 2),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const QRScanScreen()),
            );
          },
          borderRadius: BorderRadius.circular(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.qr_code_scanner_rounded,
                size: 56,
                color: Theme.of(context).primaryColor,
              ),
              const SizedBox(height: 16),
              Text(
                'Scan QR to Check-in',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: 18),
              ),
              const SizedBox(height: 8),
              Text(
                'Requires biometric authentication',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
