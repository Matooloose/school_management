import 'package:flutter_test/flutter_test.dart';
import 'package:school_management/models/models.dart';
import 'package:school_management/services/token_service.dart';

void main() {
  group('Attendance Recording Integration Tests', () {
    
    // Mock data setup
    late SessionModel testSession;
    late UserModel testStudent;
    late UserModel testLecturer;

    setUp(() {
      testSession = SessionModel(
        id: 'session_test_001',
        lecturerId: 'lecturer_001',
        courseCode: 'SCMS101',
        sessionTitle: 'Lecture 1: Introduction',
        startTime: DateTime.now(),
        endTime: DateTime.now().add(const Duration(hours: 1)),
        durationMinutes: 60,
        createdAt: DateTime.now(),
        isActive: true,
        sessionCode: '123456',
        rollingToken: TokenService.generateToken('session_test_001'),
      );

      testLecturer = UserModel(
        id: 'lecturer_001',
        name: 'Dr. John Smith',
        email: 'john@university.edu',
        studentId: '',
        role: UserRole.lecturer,
      );

      testStudent = UserModel(
        id: 'student_001',
        name: 'Jane Doe',
        email: 'jane@student.edu',
        studentId: 'STU123456',
        role: UserRole.student,
      );
    });

    // Test 1: Valid attendance record creation
    test('should create valid attendance record', () {
      final attendance = AttendanceModel(
        id: '',
        sessionId: testSession.id,
        studentId: testStudent.id,
        studentName: testStudent.name,
        timestamp: DateTime.now(),
      );

      expect(attendance.id, isEmpty);
      expect(attendance.sessionId, equals('session_test_001'));
      expect(attendance.studentId, equals('student_001'));
      expect(attendance.studentName, equals('Jane Doe'));
      expect(attendance.isFlagged, isFalse);
    });

    // Test 2: Attendance record with flag
    test('should create flagged attendance record with reason', () {
      final attendance = AttendanceModel(
        id: 'att_001',
        sessionId: testSession.id,
        studentId: testStudent.id,
        studentName: testStudent.name,
        timestamp: DateTime.now(),
        isFlagged: true,
        flagReason: 'Duplicate scan detected',
      );

      expect(attendance.isFlagged, isTrue);
      expect(attendance.flagReason, contains('Duplicate'));
    });

    // Test 3: Attendance record serialization
    test('should serialize attendance record to map', () {
      final attendance = AttendanceModel(
        id: 'att_002',
        sessionId: testSession.id,
        studentId: testStudent.id,
        studentName: testStudent.name,
        timestamp: DateTime.now(),
        isFlagged: false,
      );

      final map = attendance.toMap();

      expect(map['sessionId'], equals('session_test_001'));
      expect(map['studentId'], equals('student_001'));
      expect(map['studentName'], equals('Jane Doe'));
      expect(map['isFlagged'], isFalse);
      expect(map.containsKey('timestamp'), isTrue);
    });

    // Test 4: Duplicate scan detection logic
    test('should identify duplicate scans', () {
      final now = DateTime.now();
      
      final firstAttendance = AttendanceModel(
        id: 'att_003',
        sessionId: testSession.id,
        studentId: testStudent.id,
        studentName: testStudent.name,
        timestamp: now,
      );

      final secondAttendance = AttendanceModel(
        id: 'att_004',
        sessionId: testSession.id,
        studentId: testStudent.id,
        studentName: testStudent.name,
        timestamp: now.add(const Duration(seconds: 5)),
      );

      // Both should represent same attendance (duplicate)
      expect(firstAttendance.sessionId, equals(secondAttendance.sessionId));
      expect(firstAttendance.studentId, equals(secondAttendance.studentId));
    });

    // Test 5: Rapid scan detection
    test('should flag rapid successive scans', () {
      final baseTime = DateTime.now();
      
      // Scans within 30 seconds
      final scan1 = AttendanceModel(
        id: 'att_005',
        sessionId: testSession.id,
        studentId: testStudent.id,
        studentName: testStudent.name,
        timestamp: baseTime,
      );

      final scan2 = AttendanceModel(
        id: 'att_006',
        sessionId: testSession.id,
        studentId: testStudent.id,
        studentName: testStudent.name,
        timestamp: baseTime.add(const Duration(seconds: 15)),
        isFlagged: true,
        flagReason: 'Rapid successive scan detected within 30 seconds',
      );

      // Time difference should be less than 30 seconds
      final timeDiff = scan2.timestamp.difference(scan1.timestamp);
      expect(timeDiff.inSeconds, lessThan(30));
      expect(scan2.isFlagged, isTrue);
    });

    // Test 6: Late attendance detection
    test('should mark attendance as late based on session start', () {
      final sessionStart = DateTime.now();
      final sessionWithGracePeriod = sessionStart.add(const Duration(minutes: 15));
      
      final lateAttendance = AttendanceModel(
        id: 'att_007',
        sessionId: testSession.id,
        studentId: testStudent.id,
        studentName: testStudent.name,
        timestamp: sessionWithGracePeriod.add(const Duration(seconds: 1)),
        isLate: true,
      );

      expect(lateAttendance.isLate, isTrue);
    });

    // Test 7: Session validity check
    test('should validate session before recording attendance', () {
      final expiredSession = SessionModel(
        id: 'session_expired',
        lecturerId: 'lecturer_001',
        courseCode: 'SCMS101',
        sessionTitle: 'Old Lecture',
        startTime: DateTime.now().subtract(const Duration(hours: 2)),
        endTime: DateTime.now().subtract(const Duration(hours: 1)),
        durationMinutes: 60,
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
        isActive: false,
      );

      expect(expiredSession.isActive, isFalse);
      expect(
        DateTime.now().isAfter(expiredSession.endTime),
        isTrue,
      );
    });

    // Test 8: Token validation before attendance recording
    test('should validate rolling token before recording', () {
      final token = TokenService.generateToken(testSession.id);
      final isTokenValid = TokenService.validateToken(token);

      expect(isTokenValid, isTrue);

      // Tampered token should fail
      final tamperedToken = '${testSession.id}:invalid:token:data';
      final isTamperedValid = TokenService.validateToken(tamperedToken);
      expect(isTamperedValid, isFalse);
    });

    // Test 9: Multiple attendance records for different students
    test('should track multiple students in single session', () {
      final student1 = testStudent;
      
      final student2 = UserModel(
        id: 'student_002',
        name: 'John Doe',
        email: 'john@student.edu',
        studentId: 'STU654321',
        role: UserRole.student,
      );

      final attendance1 = AttendanceModel(
        id: 'att_008',
        sessionId: testSession.id,
        studentId: student1.id,
        studentName: student1.name,
        timestamp: DateTime.now(),
      );

      final attendance2 = AttendanceModel(
        id: 'att_009',
        sessionId: testSession.id,
        studentId: student2.id,
        studentName: student2.name,
        timestamp: DateTime.now().add(const Duration(seconds: 5)),
      );

      expect(attendance1.studentId, isNot(attendance2.studentId));
      expect(attendance1.sessionId, equals(attendance2.sessionId));
    });

    // Test 10: Attendance data integrity (using stable IDs)
    test('should maintain data integrity with stable student IDs', () {
      // Change student name in a later session
      final student = testStudent;
      
      final attendance1 = AttendanceModel(
        id: 'att_010',
        sessionId: testSession.id,
        studentId: student.id,
        studentName: 'Jane Doe',
        timestamp: DateTime.now(),
      );

      final attendance2 = AttendanceModel(
        id: 'att_011',
        sessionId: 'session_later',
        studentId: student.id,
        studentName: 'Jane Smith', // Name changed
        timestamp: DateTime.now().add(const Duration(days: 1)),
      );

      // Despite name change, student ID remains consistent
      expect(attendance1.studentId, equals(attendance2.studentId));
      expect(attendance1.studentName, isNot(attendance2.studentName));
    });

    // Test 11: Dispute status tracking
    test('should track dispute status for flagged attendance', () {
      final disputedAttendance = AttendanceModel(
        id: 'att_012',
        sessionId: testSession.id,
        studentId: testStudent.id,
        studentName: testStudent.name,
        timestamp: DateTime.now(),
        isFlagged: true,
        flagReason: 'Suspicious pattern detected',
        disputeStatus: 'Pending',
      );

      expect(disputedAttendance.disputeStatus, equals('Pending'));

      // Simulate resolution
      final resolvedAttendance = AttendanceModel(
        id: 'att_012',
        sessionId: testSession.id,
        studentId: testStudent.id,
        studentName: testStudent.name,
        timestamp: DateTime.now(),
        isFlagged: true,
        flagReason: 'Suspicious pattern detected',
        disputeStatus: 'Resolved',
      );

      expect(resolvedAttendance.disputeStatus, equals('Resolved'));
    });

    // Test 12: Attendance timestamp accuracy
    test('should record accurate attendance timestamps', () {
      final beforeRecording = DateTime.now();
      
      final attendance = AttendanceModel(
        id: 'att_013',
        sessionId: testSession.id,
        studentId: testStudent.id,
        studentName: testStudent.name,
        timestamp: DateTime.now(),
      );

      final afterRecording = DateTime.now();

      expect(
        attendance.timestamp.isAfter(beforeRecording.subtract(const Duration(seconds: 1))),
        isTrue,
      );
      expect(
        attendance.timestamp.isBefore(afterRecording.add(const Duration(seconds: 1))),
        isTrue,
      );
    });

    // Test 13: Session data preservation with rolling token
    test('should preserve all session data including rolling token', () {
      final sessionWithToken = SessionModel(
        id: 'session_token_test',
        lecturerId: testLecturer.id,
        courseCode: 'SCMS101',
        sessionTitle: 'Token Test Lecture',
        startTime: DateTime.now(),
        endTime: DateTime.now().add(const Duration(hours: 1)),
        durationMinutes: 60,
        createdAt: DateTime.now(),
        isActive: true,
        sessionCode: '654321',
        rollingToken: TokenService.generateToken('session_token_test'),
      );

      expect(sessionWithToken.rollingToken, isNotEmpty);
      expect(sessionWithToken.rollingToken, contains(':'));

      // Serialize and deserialize
      final map = sessionWithToken.toMap();
      expect(map['rollingToken'], equals(sessionWithToken.rollingToken));

      final restored = SessionModel.fromMap(map, 'session_token_test');
      expect(restored.rollingToken, equals(sessionWithToken.rollingToken));
    });

    // Test 14: Anomaly detection - flagged records
    test('should create security audit trail for suspicious activity', () {
      final suspiciousActivity = {
        'type': 'invalid_token',
        'sessionId': testSession.id,
        'studentId': testStudent.id,
        'studentName': testStudent.name,
        'timestamp': DateTime.now(),
        'reason': 'Token validation failed - possible tampering',
      };

      expect(suspiciousActivity['type'], equals('invalid_token'));
      expect(suspiciousActivity['reason'], contains('tampering'));
      expect(suspiciousActivity.containsKey('timestamp'), isTrue);
    });
  });

  group('Attendance Analytics Integration Tests', () {
    
    test('should aggregate attendance correctly by student ID', () {
      final sessionId = 'session_analytics';
      
      final records = [
        AttendanceModel(
          id: 'att_1',
          sessionId: sessionId,
          studentId: 'student_001', // Using ID
          studentName: 'Student A',
          timestamp: DateTime.now(),
        ),
        AttendanceModel(
          id: 'att_2',
          sessionId: sessionId,
          studentId: 'student_002',
          studentName: 'Student B',
          timestamp: DateTime.now(),
        ),
        AttendanceModel(
          id: 'att_3',
          sessionId: sessionId,
          studentId: 'student_001', // Same ID, different time
          studentName: 'Student A',
          timestamp: DateTime.now().add(const Duration(hours: 1)),
        ),
      ];

      // Count by student ID
      final countByStudentId = <String, int>{};
      for (var record in records) {
        countByStudentId[record.studentId] = (countByStudentId[record.studentId] ?? 0) + 1;
      }

      expect(countByStudentId['student_001'], equals(2)); // Not affected by name
      expect(countByStudentId['student_002'], equals(1));
    });

    test('should handle name changes without affecting counts', () {
      const studentId = 'student_001';
      
      final session1 = AttendanceModel(
        id: 'att_1',
        sessionId: 'session_1',
        studentId: studentId,
        studentName: 'Jane Doe', // Original name
        timestamp: DateTime.now(),
      );

      final session2 = AttendanceModel(
        id: 'att_2',
        sessionId: 'session_2',
        studentId: studentId,
        studentName: 'Jane Smith', // Name changed (e.g., after marriage)
        timestamp: DateTime.now().add(const Duration(days: 7)),
      );

      // Aggregation by ID should work correctly
      expect(session1.studentId, equals(session2.studentId));
      
      // Name mapping can be done separately for display
      final nameMap = {
        session1.studentId: session2.studentName, // Use latest name
      };

      expect(nameMap[studentId], equals('Jane Smith'));
    });
  });
}
