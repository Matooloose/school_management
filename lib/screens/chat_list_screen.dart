import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import '../providers/providers.dart';
import '../providers/chat_providers.dart';
import 'chat_room_screen.dart';
import 'contacts_screen.dart';
import 'package:intl/intl.dart';

class ChatListScreen extends ConsumerStatefulWidget {
  const ChatListScreen({super.key});

  @override
  ConsumerState<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends ConsumerState<ChatListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chatRoomsAsync = ref.watch(chatRoomsProvider);
    final user = ref.watch(userModelProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search conversations...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
      ),
      body: chatRoomsAsync.when(
        data: (rooms) {
          if (rooms.isEmpty) return _buildEmptyState(context);

          // Filtering and Sorting
          final filteredRooms = rooms.where((room) {
            final otherName = room.participantNames.entries
                .firstWhere((e) => e.key != user?.id, orElse: () => MapEntry('', ''))
                .value
                .toLowerCase();
            return otherName.contains(_searchQuery);
          }).toList();

          // Sort Pinned first, then by timestamp
          filteredRooms.sort((a, b) {
            final aPinned = a.pinnedBy.contains(user?.id);
            final bPinned = b.pinnedBy.contains(user?.id);
            if (aPinned && !bPinned) return -1;
            if (!aPinned && bPinned) return 1;
            return b.lastTimestamp.compareTo(a.lastTimestamp);
          });

          if (filteredRooms.isEmpty && _searchQuery.isNotEmpty) {
            return const Center(child: Text('No messages found'));
          }

          return SlidableAutoCloseBehavior(
            child: ListView.builder(
              itemCount: filteredRooms.length,
              itemBuilder: (context, index) {
                final room = filteredRooms[index];
                final otherParticipantName = room.participantNames.entries
                    .firstWhere((e) => e.key != user?.id, orElse: () => MapEntry('', 'User'))
                    .value;
                final unreadCount = room.unreadCounts[user?.id] ?? 0;
                final isPinned = room.pinnedBy.contains(user?.id);

                return Slidable(
                  key: ValueKey(room.id),
                  startActionPane: ActionPane(
                    motion: const ScrollMotion(),
                    children: [
                      SlidableAction(
                        onPressed: (context) => _togglePin(room.id, user?.id, !isPinned),
                        backgroundColor: Colors.blueAccent,
                        foregroundColor: Colors.white,
                        icon: isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                        label: isPinned ? 'Unpin' : 'Pin',
                      ),
                    ],
                  ),
                  endActionPane: ActionPane(
                    motion: const ScrollMotion(),
                    dismissible: DismissiblePane(onDismissed: () => _deleteRoom(room.id)),
                    children: [
                      SlidableAction(
                        onPressed: (context) => _deleteRoom(room.id),
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                        icon: Icons.delete_outline_rounded,
                        label: 'Delete',
                      ),
                    ],
                  ),
                  child: ListTile(
                    leading: Consumer(
                      builder: (context, ref, child) {
                        final otherUserId = room.participants.firstWhere((id) => id != user?.id, orElse: () => '');
                        final otherUserAsync = ref.watch(userDataProvider(otherUserId));
                        
                        return otherUserAsync.when(
                          data: (otherUser) => Stack(
                            children: [
                              CircleAvatar(
                                radius: 25,
                                backgroundColor: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                                backgroundImage: otherUser?.profileImageUrl != null ? NetworkImage(otherUser!.profileImageUrl!) : null,
                                child: otherUser?.profileImageUrl == null 
                                  ? Text(otherParticipantName[0].toUpperCase(),
                                      style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold))
                                  : null,
                              ),
                              if (isPinned)
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: CircleAvatar(
                                    radius: 8,
                                    backgroundColor: Theme.of(context).primaryColor,
                                    child: const Icon(Icons.push_pin_rounded, size: 10, color: Colors.white),
                                  ),
                                ),
                            ],
                          ),
                          loading: () => const CircleAvatar(radius: 25, child: CircularProgressIndicator(strokeWidth: 2)),
                          error: (_, __) => CircleAvatar(radius: 25, child: Text(otherParticipantName[0])),
                        );
                      },
                    ),
                    title: Text(otherParticipantName, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      room.lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: unreadCount > 0 ? FontWeight.bold : FontWeight.normal,
                        color: unreadCount > 0 ? Theme.of(context).colorScheme.onSurface : Colors.grey,
                      ),
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          DateFormat('HH:mm').format(room.lastTimestamp),
                          style: TextStyle(
                            fontSize: 12,
                            color: unreadCount > 0 ? Theme.of(context).primaryColor : Colors.grey,
                            fontWeight: unreadCount > 0 ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        if (unreadCount > 0)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(color: Theme.of(context).primaryColor, shape: BoxShape.circle),
                            child: Text(
                              unreadCount.toString(),
                              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),
                    onTap: () {
                      ref.read(firestoreServiceProvider).markAsRead(room.id, user!.id);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ChatRoomScreen(
                            chatRoomId: room.id,
                            otherParticipantName: otherParticipantName,
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Center(child: Text('Error: $e')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const ContactsScreen()),
        ),
        child: const Icon(Icons.message_rounded),
      ),
    );
  }

  void _togglePin(String roomId, String? userId, bool pin) {
    if (userId == null) return;
    ref.read(firestoreServiceProvider).togglePinChatRoom(roomId, userId, pin);
  }

  void _deleteRoom(String roomId) {
    ref.read(firestoreServiceProvider).deleteChatRoom(roomId);
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.chat_bubble_outline_rounded, size: 80, color: Colors.grey.withValues(alpha: 0.3)),
          const SizedBox(height: 24),
          const Text('No conversations yet', style: TextStyle(fontSize: 18, color: Colors.grey, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('Start a chat with a student or lecturer', style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }
}
