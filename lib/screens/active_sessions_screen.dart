import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/providers.dart';
import 'package:intl/intl.dart';

class ActiveSessionsScreen extends ConsumerWidget {
  const ActiveSessionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userModelProvider).value;
    if (user == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final sessionsAsync = ref.watch(userSessionsProvider(user.id));

    return Scaffold(
      appBar: AppBar(title: const Text('Active Sessions')),
      body: sessionsAsync.when(
        data: (sessions) => ListView.builder(
          padding: const EdgeInsets.all(24),
          itemCount: sessions.length,
          itemBuilder: (context, index) {
            final session = sessions[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 16),
              color: Theme.of(context).colorScheme.surface,
              child: ListTile(
                leading: Icon(
                  session.os.toLowerCase().contains('android') 
                      ? Icons.android_rounded 
                      : Icons.apple_rounded,
                  color: Theme.of(context).primaryColor,
                  size: 32,
                ),
                title: Text(session.deviceName, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${session.os} • ${DateFormat('yyyy-MM-dd HH:mm').format(session.lastLogin)}'),
                trailing: IconButton(
                  icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
                  onPressed: () => _revokeSession(context, ref, user.id, session.id),
                ),
              ),
            );
          },
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Center(child: Text('Error: $e')),
      ),
    );
  }

  Future<void> _revokeSession(BuildContext context, WidgetRef ref, String uid, String sessionId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Revoke Session?'),
        content: const Text('This will log the device out of your account.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Revoke')),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(firestoreServiceProvider).revokeSession(uid, sessionId);
    }
  }
}
