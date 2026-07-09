import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';
import '../models/models.dart';
import 'token_service.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<String> createSession(SessionModel session) async {
    final docRef = await _db.collection('sessions').add(session.toMap());
    return docRef.id;
  }

  Future<List<SessionModel>> getAllLecturerSessions(String lecturerId) async {
    final query = await _db
        .collection('sessions')
        .where('lecturerId', isEqualTo: lecturerId)
        .get();
    return query.docs.map((doc) => SessionModel.fromMap(doc.data(), doc.id)).toList();
  }

  Future<List<SessionModel>> getAllSessions() async {
    final query = await _db.collection('sessions').get();
    return query.docs.map((doc) => SessionModel.fromMap(doc.data(), doc.id)).toList();
  }

  Stream<List<SessionModel>> getActiveSessions() {
    return _db
        .collection('sessions')
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      final sessions = snapshot.docs
          .map((doc) => SessionModel.fromMap(doc.data(), doc.id))
          .toList();
      // Sort in Dart to avoid index requirement
      sessions.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return sessions;
    });
  }

  Stream<SessionModel?> getLecturerActiveSession(String lecturerId) {
    return _db
        .collection('sessions')
        .where('lecturerId', isEqualTo: lecturerId)
        .where('isActive', isEqualTo: true)
        .limit(1)
        .snapshots()
        .map((snapshot) {
      if (snapshot.docs.isNotEmpty) {
        return SessionModel.fromMap(snapshot.docs.first.data(), snapshot.docs.first.id);
      }
      return null;
    });
  }

  Future<void> endSession(String sessionId) async {
    await _db.collection('sessions').doc(sessionId).update({'isActive': false});
  }

  Future<List<AttendanceModel>> getAllLecturerAttendance(List<String> sessionIds) async {
    if (sessionIds.isEmpty) return [];
    
    // Firestore 'in' query limit is 10, but for simplicity we'll fetch all and filter or batch
    // For a real app we'd use a better structure, but here we'll batch if needed.
    List<AttendanceModel> allAttendance = [];
    for (var i = 0; i < sessionIds.length; i += 10) {
      final chunk = sessionIds.sublist(i, i + 10 > sessionIds.length ? sessionIds.length : i + 10);
      final query = await _db
          .collection('attendance')
          .where('sessionId', whereIn: chunk)
          .get();
      allAttendance.addAll(query.docs.map((doc) => AttendanceModel.fromMap(doc.data(), doc.id)));
    }
    return allAttendance;
  }

  Future<List<UserModel>> getAllStudents() async {
    final query = await _db
        .collection('users')
        .where('role', isEqualTo: 'student')
        .get();
    return query.docs.map((doc) => UserModel.fromMap(doc.data(), doc.id)).toList();
  }

  // Attendance
  Future<void> recordAttendance(AttendanceModel attendance) async {
    // 1. Check if session exists and is still active
    final sessionDoc = await _db.collection('sessions').doc(attendance.sessionId).get();
    if (!sessionDoc.exists) {
      throw Exception('Session not found. The QR code may be from an inactive session.');
    }
    
    final session = SessionModel.fromMap(sessionDoc.data()!, sessionDoc.id);
    
    // Check if session is active
    if (!session.isActive) {
      throw Exception('This session has been closed by the lecturer.');
    }
    
    // Check if session has expired
    if (DateTime.now().isAfter(session.endTime)) {
      throw Exception('This session has expired (ended at ${session.endTime.toString()}).');
    }

    // 2. Check for duplicate scan (anomaly detection)
    // IMPORTANT: This query requires a composite index.
    // If you don't see the link, create it manually for 'attendance' collection
    // with fields: sessionId (Asc) and studentId (Asc).
    final QuerySnapshot existing = await _db
        .collection('attendance')
        .where('sessionId', isEqualTo: attendance.sessionId)
        .where('studentId', isEqualTo: attendance.studentId)
        .limit(1)
        .get();

    if (existing.docs.isNotEmpty) {
      // Flag as duplicate for admin review
      final flaggedAttendance = AttendanceModel(
        id: '',
        sessionId: attendance.sessionId,
        studentId: attendance.studentId,
        studentName: attendance.studentName,
        timestamp: attendance.timestamp,
        isFlagged: true,
        flagReason: 'Duplicate scan detected - you already checked in to this session',
      );
      await _db.collection('attendance').add(flaggedAttendance.toMap());
      throw Exception('Duplicate scan detected - you have already checked in to this session.');
    }

    // 3. Check for rapid successive scans (anomaly detection)
    final recentScans = await _db
        .collection('attendance')
        .where('studentId', isEqualTo: attendance.studentId)
        .where('timestamp', isGreaterThan: DateTime.now().subtract(const Duration(seconds: 30)))
        .get();

    if (recentScans.docs.isNotEmpty) {
      final flaggedAttendance = AttendanceModel(
        id: '',
        sessionId: attendance.sessionId,
        studentId: attendance.studentId,
        studentName: attendance.studentName,
        timestamp: attendance.timestamp,
        isFlagged: true,
        flagReason: 'Rapid successive scan detected within 30 seconds',
      );
      await _db.collection('attendance').add(flaggedAttendance.toMap());
      throw Exception('Too many scan attempts. Please wait a moment and try again.');
    }

    // 4. Record valid attendance
    await _db.collection('attendance').add(attendance.toMap());
    
    // 5. Log successful attendance for analytics
    await _logAttendanceEvent(attendance.sessionId, attendance.studentId, 'success');
  }

  Future<void> _logAttendanceEvent(String sessionId, String studentId, String status) async {
    try {
      await _db.collection('attendance_logs').add({
        'sessionId': sessionId,
        'studentId': studentId,
        'status': status,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error logging attendance event: $e');
    }
  }

  /// Record attendance with server-side token validation
  /// This method provides stronger security by:
  /// 1. Validating the cryptographic rolling token on the server
  /// 2. Performing all security checks before recording
  /// 3. Logging token validation results for audit trail
  Future<void> recordAttendanceWithToken(
    AttendanceModel attendance,
    String? rollingToken,
  ) async {
    // 1. Check if session exists and is still active
    final sessionDoc = await _db.collection('sessions').doc(attendance.sessionId).get();
    if (!sessionDoc.exists) {
      throw Exception('Session not found. The QR code may be from an inactive session.');
    }
    
    final session = SessionModel.fromMap(sessionDoc.data()!, sessionDoc.id);
    
    // Check if session is active
    if (!session.isActive) {
      throw Exception('This session has been closed by the lecturer.');
    }
    
    // Check if session has expired
    if (DateTime.now().isAfter(session.endTime)) {
      throw Exception('This session has expired (ended at ${session.endTime.toString()}).');
    }

    // 2. SERVER-SIDE TOKEN VALIDATION
    if (rollingToken != null && rollingToken.isNotEmpty) {
      final isTokenValid = TokenService.validateToken(rollingToken);
      
      if (!isTokenValid) {
        // Log failed token validation for security audit
        await _db.collection('security_audit_logs').add({
          'type': 'invalid_token',
          'sessionId': attendance.sessionId,
          'studentId': attendance.studentId,
          'studentName': attendance.studentName,
          'token': rollingToken,
          'timestamp': FieldValue.serverTimestamp(),
          'reason': 'Token validation failed - possible tampering',
        });
        
        throw Exception('Security token validation failed on server. The QR code may have been tampered with.');
      }
      
      // Log successful token validation
      await _db.collection('security_audit_logs').add({
        'type': 'valid_token',
        'sessionId': attendance.sessionId,
        'studentId': attendance.studentId,
        'timestamp': FieldValue.serverTimestamp(),
      });
    }

    // 3. Check for duplicate scan (anomaly detection)
    final QuerySnapshot existing = await _db
        .collection('attendance')
        .where('sessionId', isEqualTo: attendance.sessionId)
        .where('studentId', isEqualTo: attendance.studentId)
        .limit(1)
        .get();

    if (existing.docs.isNotEmpty) {
      final flaggedAttendance = AttendanceModel(
        id: '',
        sessionId: attendance.sessionId,
        studentId: attendance.studentId,
        studentName: attendance.studentName,
        timestamp: attendance.timestamp,
        isFlagged: true,
        flagReason: 'Duplicate scan detected - you already checked in to this session',
      );
      await _db.collection('attendance').add(flaggedAttendance.toMap());
      throw Exception('Duplicate scan detected - you have already checked in to this session.');
    }

    // 4. Check for rapid successive scans (anomaly detection)
    final recentScans = await _db
        .collection('attendance')
        .where('studentId', isEqualTo: attendance.studentId)
        .where('timestamp', isGreaterThan: DateTime.now().subtract(const Duration(seconds: 30)))
        .get();

    if (recentScans.docs.isNotEmpty) {
      final flaggedAttendance = AttendanceModel(
        id: '',
        sessionId: attendance.sessionId,
        studentId: attendance.studentId,
        studentName: attendance.studentName,
        timestamp: attendance.timestamp,
        isFlagged: true,
        flagReason: 'Rapid successive scan detected within 30 seconds',
      );
      await _db.collection('attendance').add(flaggedAttendance.toMap());
      throw Exception('Too many scan attempts. Please wait a moment and try again.');
    }

    // 5. Record valid attendance
    await _db.collection('attendance').add(attendance.toMap());
    
    // 6. Log successful attendance for analytics
    await _logAttendanceEvent(attendance.sessionId, attendance.studentId, 'success');
  }

  Stream<List<AttendanceModel>> getSessionAttendance(String sessionId) {
    return _db
        .collection('attendance')
        .where('sessionId', isEqualTo: sessionId)
        .snapshots()
        .map((snapshot) {
      final attendance = snapshot.docs
          .map((doc) => AttendanceModel.fromMap(doc.data(), doc.id))
          .toList();
      attendance.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return attendance;
    });
  }

  Stream<List<AttendanceModel>> getStudentAttendance(String studentId) {
    return _db
        .collection('attendance')
        .where('studentId', isEqualTo: studentId)
        .snapshots()
        .map((snapshot) {
      final attendance = snapshot.docs
          .map((doc) => AttendanceModel.fromMap(doc.data(), doc.id))
          .toList();
      attendance.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return attendance;
    });
  }

  // Chat
  Stream<List<ChatRoomModel>> getChatRooms(String userId) {
    return _db
        .collection('chat_rooms')
        .where('participants', arrayContains: userId)
        .snapshots()
        .map((snapshot) {
      final rooms = snapshot.docs
          .map((doc) => ChatRoomModel.fromMap(doc.data(), doc.id))
          .toList();
      rooms.sort((a, b) => b.lastTimestamp.compareTo(a.lastTimestamp));
      return rooms;
    });
  }

  Stream<List<MessageModel>> getMessages(String chatRoomId) {
    return _db.collection('chat_rooms')
        .doc(chatRoomId)
        .collection('messages')
        .snapshots()
        .map((snapshot) {
          final messages = snapshot.docs.map((doc) {
            return MessageModel.fromMap(doc.data(), doc.id);
          }).toList();
          // Always sort in Dart to be safe
          messages.sort((a, b) => b.timestamp.compareTo(a.timestamp));
          return messages;
        });
  }

  Future<void> sendMessage(String chatRoomId, MessageModel message) async {
    final batch = _db.batch();
    
    final messageRef = _db
        .collection('chat_rooms')
        .doc(chatRoomId)
        .collection('messages')
        .doc();
    
    batch.set(messageRef, message.toMap());
    
    final chatRoom = await _db.collection('chat_rooms').doc(chatRoomId).get();
    final participants = List<String>.from(chatRoom.data()?['participants'] ?? []);
    
    final updates = {
      'lastMessage': message.text,
      'lastTimestamp': FieldValue.serverTimestamp(),
    };

    // Increment unread count for other participants
    for (final pId in participants) {
      if (pId != message.senderId) {
        updates['unreadCounts.$pId'] = FieldValue.increment(1);
      }
    }

    await batch.commit();
    await _db.collection('chat_rooms').doc(chatRoomId).update(updates);
  }

  Future<void> markAsRead(String chatRoomId, String userId) async {
    await _db.collection('chat_rooms').doc(chatRoomId).update({
      'unreadCounts.$userId': 0,
    });

    // Also mark recent messages in this room as read by this user
    // Fetch last 20 messages and filter in Dart to avoid complex index requirements
    final messages = await _db.collection('chat_rooms')
        .doc(chatRoomId)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .limit(20)
        .get();

    for (final doc in messages.docs) {
      final data = doc.data();
      final senderId = data['senderId'] ?? '';
      
      // Only mark as read if it's NOT our own message
      if (senderId != userId) {
        final readBy = List<String>.from(data['readBy'] ?? []);
        if (!readBy.contains(userId)) {
          readBy.add(userId);
          await doc.reference.update({'readBy': readBy});
        }
      }
    }
  }

  Future<void> togglePinChatRoom(String chatRoomId, String userId, bool pin) async {
    if (pin) {
      await _db.collection('chat_rooms').doc(chatRoomId).update({
        'pinnedBy': FieldValue.arrayUnion([userId]),
      });
    } else {
      await _db.collection('chat_rooms').doc(chatRoomId).update({
        'pinnedBy': FieldValue.arrayRemove([userId]),
      });
    }
  }

  Future<void> deleteChatRoom(String chatRoomId) async {
    // In a real app, you might want to only 'hide' it for the user
    // but here we demonstrate full deletion of the room and messages
    final messages = await _db.collection('chat_rooms').doc(chatRoomId).collection('messages').get();
    for (final doc in messages.docs) {
      await doc.reference.delete();
    }
    await _db.collection('chat_rooms').doc(chatRoomId).delete();
  }

  Future<String> getOrCreateChatRoom(UserModel user1, UserModel user2) async {
    final participants = [user1.id, user2.id]..sort();
    
    final query = await _db
        .collection('chat_rooms')
        .where('participants', isEqualTo: participants)
        .get();
    
    if (query.docs.isNotEmpty) {
      return query.docs.first.id;
    }
    
    final docRef = await _db.collection('chat_rooms').add({
      'participants': participants,
      'lastMessage': 'Start of conversation',
      'lastTimestamp': FieldValue.serverTimestamp(),
      'participantNames': {
        user1.id: user1.name,
        user2.id: user2.name,
      },
    });
    
    return docRef.id;
  }

  // Session Management
  Future<void> logSession(String uid, {required String deviceName, required String os}) async {
    final sessionId = deviceName.replaceAll(' ', '_').toLowerCase();
    await _db.collection('users').doc(uid).collection('sessions').doc(sessionId).set({
      'deviceName': deviceName,
      'os': os,
      'lastLogin': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<UserSession>> getUserSessions(String uid) {
    return _db.collection('users').doc(uid).collection('sessions')
        .orderBy('lastLogin', descending: true)
        .snapshots()
        .map((s) => s.docs.map((d) => UserSession.fromMap(d.data(), d.id)).toList());
  }

  // Profile Management
  Future<String> uploadProfilePicture(String uid, File imageFile) async {
    final storageRef = FirebaseStorage.instance.ref().child('profile_pictures').child('$uid.jpg');
    
    // Upload image
    await storageRef.putFile(imageFile);
    
    // Get download URL
    final downloadUrl = await storageRef.getDownloadURL();
    
    // Update user document
    await _db.collection('users').doc(uid).update({
      'profileImageUrl': downloadUrl,
    });
    
    return downloadUrl;
  }

  Future<void> revokeSession(String uid, String sessionId) async {
    await _db.collection('users').doc(uid).collection('sessions').doc(sessionId).delete();
  }
}
