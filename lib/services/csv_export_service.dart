import 'package:intl/intl.dart';
import '../models/models.dart';

class CsvExportService {
  static String generateAttendanceCSV(List<AttendanceModel> records, String studentName) {
    final buffer = StringBuffer();
    
    // Headers
    buffer.writeln('Attendance Report for $studentName');
    buffer.writeln('Generated: ${DateFormat('MMM dd, yyyy - hh:mm a').format(DateTime.now())}');
    buffer.writeln('');
    buffer.writeln('Session ID,Student Name,Timestamp,Status,Flag Reason');
    
    // Data rows
    for (final record in records) {
      final status = record.isFlagged ? 'Flagged' : 'Confirmed';
      final flagReason = record.flagReason ?? '';
      
      buffer.writeln(
        '${_escapeCsv(record.sessionId)},'
        '${_escapeCsv(record.studentName)},'
        '${DateFormat('MMM dd, yyyy - HH:mm').format(record.timestamp)},'
        '$status,'
        '${_escapeCsv(flagReason)}'
      );
    }
    
    // Summary
    buffer.writeln('');
    buffer.writeln('Summary');
    final confirmed = records.where((r) => !r.isFlagged).length;
    final flagged = records.where((r) => r.isFlagged).length;
    final percentage = records.isEmpty ? 0.0 : ((confirmed / records.length) * 100);
    
    buffer.writeln('Total Records: ${records.length}');
    buffer.writeln('Confirmed: $confirmed');
    buffer.writeln('Flagged: $flagged');
    buffer.writeln('Success Rate: ${percentage.toStringAsFixed(1)}%');
    
    return buffer.toString();
  }

  static String generateSessionAnalyticsCSV(
    String lecturerName,
    Map<String, dynamic> analyticsData,
  ) {
    final buffer = StringBuffer();
    
    buffer.writeln('Class Analytics Report');
    buffer.writeln('Lecturer: $lecturerName');
    buffer.writeln('Generated: ${DateFormat('MMM dd, yyyy - hh:mm a').format(DateTime.now())}');
    buffer.writeln('');
    
    buffer.writeln('Key Metrics');
    buffer.writeln('Total Sessions: ${analyticsData['totalSessions']}');
    buffer.writeln('Average Attendance: ${((analyticsData['avgAttendance'] ?? 0.0) as num).toStringAsFixed(1)} students');
    
    // Use studentId for data integrity, but display the name
    final highestStudentId = analyticsData['highestStudentId'] ?? 'N/A';
    final highestStudent = analyticsData['highestStudent'] ?? 'N/A';
    final highestCount = analyticsData['highestCount'] ?? 0;
    
    final lowestStudentId = analyticsData['lowestStudentId'] ?? 'N/A';
    final lowestStudent = analyticsData['lowestStudent'] ?? 'N/A';
    final lowestCount = analyticsData['lowestCount'] ?? 0;
    
    buffer.writeln('Highest Attending Student: $highestStudent ($highestStudentId - $highestCount sessions)');
    buffer.writeln('Lowest Attending Student: $lowestStudent ($lowestStudentId - $lowestCount sessions)');
    
    return buffer.toString();
  }

  static String generateSystemAuditCSV(List<Map<String, dynamic>> auditLogs) {
    final buffer = StringBuffer();
    
    buffer.writeln('System Audit Log');
    buffer.writeln('Generated: ${DateFormat('MMM dd, yyyy - hh:mm a').format(DateTime.now())}');
    buffer.writeln('');
    buffer.writeln('Timestamp,Action,User ID,Details,Status');
    
    for (final log in auditLogs) {
      buffer.writeln(
        '${log['timestamp']},'
        '${_escapeCsv(log['action'])},'
        '${log['userId']},'
        '${_escapeCsv(log['details'])},'
        '${log['status']}'
      );
    }
    
    return buffer.toString();
  }

  static String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  static Future<void> saveCSV(String fileName, String content) async {
    try {
      // For mobile, this would use path_provider to get app documents directory
      // For now, we'll just return the content as a file path simulation
      print('CSV Content ready for $fileName');
      print(content);
    } catch (e) {
      print('Error saving CSV: $e');
      rethrow;
    }
  }
}
