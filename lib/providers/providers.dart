import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/models.dart';
import '../utils/theme.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());
final firestoreServiceProvider = Provider<FirestoreService>((ref) => FirestoreService());

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).user;
});

final userModelProvider = FutureProvider<UserModel?>((ref) async {
  final user = ref.watch(authStateProvider).value;
  if (user != null) {
    return ref.watch(authServiceProvider).getUserData(user.uid);
  }
  return null;
});

final userDataProvider = FutureProvider.family<UserModel?, String>((ref, uid) async {
  return ref.watch(authServiceProvider).getUserData(uid);
});

final activeSessionsProvider = StreamProvider<List<SessionModel>>((ref) {
  return ref.watch(firestoreServiceProvider).getActiveSessions();
});

final userSessionsProvider = StreamProvider.family<List<UserSession>, String>((ref, userId) {
  return ref.watch(firestoreServiceProvider).getUserSessions(userId);
});

final lecturerActiveSessionProvider = StreamProvider.family<SessionModel?, String>((ref, lecturerId) {
  return ref.watch(firestoreServiceProvider).getLecturerActiveSession(lecturerId);
});

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);
final primaryColorProvider = StateProvider<Color>((ref) => AppTheme.availableColors.first);
final backgroundColorProvider = StateProvider<Color?>((ref) => null);

final analyticsDataProvider = FutureProvider.family<Map<String, dynamic>, String>((ref, userId) async {
  final service = ref.read(firestoreServiceProvider);
  final user = ref.read(userModelProvider).value;
  
  if (user == null) return {};

  if (user.role == UserRole.lecturer) {
    final sessions = await service.getAllLecturerSessions(user.id);
    final sessionIds = sessions.map((s) => s.id).toList();
    final attendance = await service.getAllLecturerAttendance(sessionIds);
    final allStudents = await service.getAllStudents();

    // Group attendance by STUDENT ID (not name) for data integrity
    // Create a mapping of studentId -> studentName for display
    final studentIdToName = <String, String>{};
    for (var s in allStudents) {
      studentIdToName[s.id] = s.name;
    }

    final studentStats = <String, int>{}; // studentId -> count
    for (var a in attendance) {
      studentStats[a.studentId] = (studentStats[a.studentId] ?? 0) + 1;
    }

    // Include students with 0 attendance
    for (var s in allStudents) {
      if (!studentStats.containsKey(s.id)) {
        studentStats[s.id] = 0;
      }
    }

    final sortedStudents = studentStats.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return {
      'avgAttendance': sessions.isEmpty ? 0.0 : (attendance.length / sessions.length),
      'totalSessions': sessions.length,
      // Display name but store studentId for integrity
      'highestStudentId': sortedStudents.isEmpty ? 'N/A' : sortedStudents.first.key,
      'highestStudent': sortedStudents.isEmpty ? 'N/A' : (studentIdToName[sortedStudents.first.key] ?? 'Unknown'),
      'highestCount': sortedStudents.isEmpty ? 0 : sortedStudents.first.value,
      'lowestStudentId': sortedStudents.isEmpty ? 'N/A' : sortedStudents.last.key,
      'lowestStudent': sortedStudents.isEmpty ? 'N/A' : (studentIdToName[sortedStudents.last.key] ?? 'Unknown'),
      'lowestCount': sortedStudents.isEmpty ? 0 : sortedStudents.last.value,
      'chartData': sessions.map((s) {
        final count = attendance.where((a) => a.sessionId == s.id).length;
        return {'title': s.courseCode, 'value': count.toDouble()};
      }).toList(),
      'studentIdToName': studentIdToName, // For display mapping
    };
  } else {
    // Student Logic - Calculate attendance across ALL sessions (past and active)
    final allSessions = await service.getAllSessions();
    final studentAttendanceStream = service.getStudentAttendance(user.id);
    final studentAttendance = await studentAttendanceStream.first;
    
    final totalSessions = allSessions.length;
    final attendedCount = studentAttendance.length;
    final percentage = totalSessions == 0 ? 0.0 : (attendedCount / totalSessions);
    
    // Group attendance by courseCode
    final moduleStats = <String, Map<String, dynamic>>{};
    for (var session in allSessions) {
      final code = session.courseCode;
      if (!moduleStats.containsKey(code)) {
        moduleStats[code] = {
          'name': session.sessionTitle, // Using sessionTitle as a proxy for module name
          'code': code,
          'attended': 0,
          'total': 0,
        };
      }
      moduleStats[code]!['total'] = (moduleStats[code]!['total'] as int) + 1;
      
      final didAttend = studentAttendance.any((a) => a.sessionId == session.id);
      if (didAttend) {
        moduleStats[code]!['attended'] = (moduleStats[code]!['attended'] as int) + 1;
      }
    }

    // Calculate percentages for each module
    final moduleList = moduleStats.values.map((m) {
      final attended = m['attended'] as int;
      final total = m['total'] as int;
      return {
        ...m,
        'percentage': total == 0 ? 0.0 : (attended / total),
      };
    }).toList();
    
    return {
      'percentage': percentage,
      'attendedCount': attendedCount,
      'totalSessions': totalSessions,
      'modules': moduleList,
      'attendanceList': studentAttendance,
      'allSessions': allSessions,
    };
  }
});
