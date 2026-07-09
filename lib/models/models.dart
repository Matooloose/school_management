import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole { student, lecturer, admin }

class UserModel {
  final String id;
  final String name;
  final String email;
  final String studentId; // Only for students
  final UserRole role;
  final bool biometricsEnabled;
  final bool biometricEnrollmentVerified; // Check if enrollment needs re-confirmation
  final String? profileImageUrl;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.studentId,
    required this.role,
    this.biometricsEnabled = false,
    this.biometricEnrollmentVerified = true,
    this.profileImageUrl,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    return UserModel(
      id: id,
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      studentId: map['studentId'] ?? '',
      role: UserRole.values.firstWhere(
        (e) => e.toString().split('.').last == map['role'],
        orElse: () => UserRole.student,
      ),
      biometricsEnabled: map['biometricsEnabled'] ?? false,
      biometricEnrollmentVerified: map['biometricEnrollmentVerified'] ?? true,
      profileImageUrl: map['profileImageUrl'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'studentId': studentId,
      'role': role.toString().split('.').last,
      'biometricsEnabled': biometricsEnabled,
      'biometricEnrollmentVerified': biometricEnrollmentVerified,
      'profileImageUrl': profileImageUrl,
    };
  }
}

class AttendanceModel {
  final String id;
  final String sessionId;
  final String studentId;
  final String studentName;
  final DateTime timestamp;
  final bool isFlagged;
  final String? flagReason;
  final String? disputeStatus; // Pending, Resolved, Rejected
  final bool isLate;

  AttendanceModel({
    required this.id,
    required this.sessionId,
    required this.studentId,
    required this.studentName,
    required this.timestamp,
    this.isFlagged = false,
    this.flagReason,
    this.disputeStatus,
    this.isLate = false,
  });

  factory AttendanceModel.fromMap(Map<String, dynamic> map, String id) {
    return AttendanceModel(
      id: id,
      sessionId: map['sessionId'] ?? '',
      studentId: map['studentId'] ?? '',
      studentName: map['studentName'] ?? '',
      timestamp: (map['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isFlagged: map['isFlagged'] ?? false,
      flagReason: map['flagReason'],
      disputeStatus: map['disputeStatus'],
      isLate: map['isLate'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'sessionId': sessionId,
      'studentId': studentId,
      'studentName': studentName,
      'timestamp': Timestamp.fromDate(timestamp),
      'isFlagged': isFlagged,
      'flagReason': flagReason,
      'disputeStatus': disputeStatus,
      'isLate': isLate,
    };
  }
}

class AnnouncementModel {
  final String id;
  final String lecturerId;
  final String lecturerName;
  final String courseCode;
  final String message;
  final DateTime timestamp;

  AnnouncementModel({
    required this.id,
    required this.lecturerId,
    required this.lecturerName,
    required this.courseCode,
    required this.message,
    required this.timestamp,
  });

  factory AnnouncementModel.fromMap(Map<String, dynamic> map, String id) {
    return AnnouncementModel(
      id: id,
      lecturerId: map['lecturerId'] ?? '',
      lecturerName: map['lecturerName'] ?? '',
      courseCode: map['courseCode'] ?? '',
      message: map['message'] ?? '',
      timestamp: (map['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'lecturerId': lecturerId,
      'lecturerName': lecturerName,
      'courseCode': courseCode,
      'message': message,
      'timestamp': Timestamp.fromDate(timestamp),
    };
  }
}

class SessionModel {
  final String id;
  final String lecturerId;
  final String courseCode;
  final String sessionTitle;
  final DateTime startTime;
  final DateTime endTime;
  final int durationMinutes;
  final DateTime createdAt;
  final bool isActive;
  final String? sessionCode; // 6-digit access code for students
  final String? rollingToken; // Cryptographic rolling token for QR validation

  SessionModel({
    required this.id,
    required this.lecturerId,
    required this.courseCode,
    required this.sessionTitle,
    required this.startTime,
    required this.endTime,
    required this.durationMinutes,
    required this.createdAt,
    this.isActive = true,
    this.sessionCode,
    this.rollingToken,
  });

  factory SessionModel.fromMap(Map<String, dynamic> map, String id) {
    return SessionModel(
      id: id,
      lecturerId: map['lecturerId'] ?? '',
      courseCode: map['courseCode'] ?? '',
      sessionTitle: map['sessionTitle'] ?? '',
      startTime: (map['startTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endTime: (map['endTime'] as Timestamp?)?.toDate() ?? DateTime.now().add(const Duration(hours: 1)),
      durationMinutes: map['durationMinutes'] ?? 60,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isActive: map['isActive'] ?? true,
      sessionCode: map['sessionCode'],
      rollingToken: map['rollingToken'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'lecturerId': lecturerId,
      'courseCode': courseCode,
      'sessionTitle': sessionTitle,
      'startTime': Timestamp.fromDate(startTime),
      'endTime': Timestamp.fromDate(endTime),
      'durationMinutes': durationMinutes,
      'createdAt': Timestamp.fromDate(createdAt),
      'isActive': isActive,
      'sessionCode': sessionCode,
      'rollingToken': rollingToken,
    };
  }
}

class ChatRoomModel {
  final String id;
  final List<String> participants;
  final String lastMessage;
  final DateTime lastTimestamp;
  final Map<String, String> participantNames;
  final Map<String, int> unreadCounts;
  final List<String> pinnedBy;

  ChatRoomModel({
    required this.id,
    required this.participants,
    required this.lastMessage,
    required this.lastTimestamp,
    required this.participantNames,
    this.unreadCounts = const {},
    this.pinnedBy = const [],
  });

  factory ChatRoomModel.fromMap(Map<String, dynamic> map, String id) {
    return ChatRoomModel(
      id: id,
      participants: List<String>.from(map['participants'] ?? []),
      lastMessage: map['lastMessage'] ?? '',
      lastTimestamp: (map['lastTimestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      participantNames: Map<String, String>.from(map['participantNames'] ?? {}),
      unreadCounts: Map<String, int>.from(map['unreadCounts'] ?? {}),
      pinnedBy: List<String>.from(map['pinnedBy'] ?? []),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'participants': participants,
      'lastMessage': lastMessage,
      'lastTimestamp': Timestamp.fromDate(lastTimestamp),
      'participantNames': participantNames,
      'unreadCounts': unreadCounts,
      'pinnedBy': pinnedBy,
    };
  }
}

class MessageModel {
  final String id;
  final String senderId;
  final String senderName;
  final String text;
  final DateTime timestamp;
  final List<String> readBy;
  final bool isPending;
  final bool isSystem;

  MessageModel({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.timestamp,
    this.readBy = const [],
    this.isPending = false,
    this.isSystem = false,
  });

  factory MessageModel.fromMap(Map<String, dynamic> map, String id, {bool isPending = false}) {
    return MessageModel(
      id: id,
      senderId: map['senderId'] ?? '',
      senderName: map['senderName'] ?? '',
      text: map['text'] ?? '',
      timestamp: (map['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      readBy: List<String>.from(map['readBy'] ?? []),
      isPending: isPending,
      isSystem: map['isSystem'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'senderId': senderId,
      'senderName': senderName,
      'text': text,
      'timestamp': Timestamp.fromDate(timestamp),
      'readBy': readBy,
      'isSystem': isSystem,
    };
  }
}

class UserSession {
  final String id;
  final String deviceName;
  final String os;
  final DateTime lastLogin;

  UserSession({
    required this.id,
    required this.deviceName,
    required this.os,
    required this.lastLogin,
  });

  factory UserSession.fromMap(Map<String, dynamic> map, String id) {
    return UserSession(
      id: id,
      deviceName: map['deviceName'] ?? 'Unknown Device',
      os: map['os'] ?? 'Unknown OS',
      lastLogin: (map['lastLogin'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'deviceName': deviceName,
      'os': os,
      'lastLogin': Timestamp.fromDate(lastLogin),
    };
  }
}
