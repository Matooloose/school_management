import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/providers.dart';
import '../providers/chat_providers.dart';
import '../services/notification_service.dart';

class ChatNotificationWrapper extends ConsumerStatefulWidget {
  final Widget child;
  const ChatNotificationWrapper({super.key, required this.child});

  @override
  ConsumerState<ChatNotificationWrapper> createState() => _ChatNotificationWrapperState();
}

class _ChatNotificationWrapperState extends ConsumerState<ChatNotificationWrapper> {
  @override
  void initState() {
    super.initState();
    _initNotifications();
  }

  Future<void> _initNotifications() async {
    await ref.read(notificationServiceProvider).init();
  }

  @override
  Widget build(BuildContext context) {
    // Listen to chat rooms for new messages
    ref.listen(chatRoomsProvider, (previous, next) {
      if (next.hasValue) {
        final rooms = next.value!;
        final user = ref.read(userModelProvider).value;
        if (user == null) return;

        // Check for new messages in any room
        for (final room in rooms) {
          // Check if the last message is very recent (within 5 seconds)
          // and skip the 'Start of conversation' placeholder.
          final timeDiff = DateTime.now().difference(room.lastTimestamp).inSeconds;
          
          if (timeDiff < 5 && room.lastMessage != 'Start of conversation') {
             final otherName = room.participantNames.entries
                  .firstWhere((e) => e.key != user.id, orElse: () => MapEntry('', 'User'))
                  .value;
                  
            ref.read(notificationServiceProvider).showNotification(
              title: otherName,
              body: room.lastMessage,
              payload: room.id,
            );
          }
        }
      }
    });

    return widget.child;
  }
}
