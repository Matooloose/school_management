import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers.dart';
import '../models/models.dart';

final chatRoomsProvider = StreamProvider.autoDispose<List<ChatRoomModel>>((ref) {
  final user = ref.watch(userModelProvider).value;
  if (user == null) return Stream.value([]);
  return ref.watch(firestoreServiceProvider).getChatRooms(user.id);
});

final chatMessagesProvider = StreamProvider.family.autoDispose<List<MessageModel>, String>((ref, roomId) {
  return ref.watch(firestoreServiceProvider).getMessages(roomId);
});

final allUsersProvider = FutureProvider.autoDispose<List<UserModel>>((ref) async {
  final query = await ref.read(firestoreServiceProvider).getAllStudents(); // We can expand this
  // Also get lecturers
  // For now let's just get all users
  return query;
});
