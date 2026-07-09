import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/providers.dart';
import '../providers/chat_providers.dart';
import 'chat_room_screen.dart';

class ContactsScreen extends ConsumerWidget {
  const ContactsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(allUsersProvider);
    final currentUser = ref.watch(userModelProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Start Chat')),
      body: usersAsync.when(
        data: (users) {
          final otherUsers = users.where((u) => u.id != currentUser?.id).toList();
          return ListView.builder(
            itemCount: otherUsers.length,
            itemBuilder: (context, index) {
              final user = otherUsers[index];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                  backgroundImage: user.profileImageUrl != null ? NetworkImage(user.profileImageUrl!) : null,
                  child: user.profileImageUrl == null ? Text(user.name[0]) : null,
                ),
                title: Text(user.name),
                subtitle: Text(user.role.toString().split('.').last),
                onTap: () async {
                  if (currentUser == null) return;
                  final roomId = await ref.read(firestoreServiceProvider).getOrCreateChatRoom(currentUser, user);
                  if (context.mounted) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ChatRoomScreen(
                          chatRoomId: roomId,
                          otherParticipantName: user.name,
                        ),
                      ),
                    );
                  }
                },
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Center(child: Text('Error: $e')),
      ),
    );
  }
}
