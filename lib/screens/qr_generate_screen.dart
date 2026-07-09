import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../providers/providers.dart';
import '../models/models.dart';
import '../services/token_service.dart';
import 'dart:convert';
import 'package:intl/intl.dart';
import 'dart:math';

class QRGenerateScreen extends ConsumerStatefulWidget {
  const QRGenerateScreen({super.key});

  @override
  ConsumerState<QRGenerateScreen> createState() => _QRGenerateScreenState();
}

class _QRGenerateScreenState extends ConsumerState<QRGenerateScreen> {
  final _courseCodeController = TextEditingController();
  final _titleController = TextEditingController();
  DateTime _selectedDateTime = DateTime.now();
  int _durationMinutes = 60;
  bool _isGenerating = false;

  String _generateSessionCode() {
    final random = Random();
    const chars = '0123456789';
    return List.generate(6, (index) => chars[random.nextInt(chars.length)]).join();
  }

  Future<void> _selectDateTime() async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (pickedDate != null) {
      final TimeOfDay? pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
      );
      if (pickedTime != null) {
        setState(() {
          _selectedDateTime = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
        });
      }
    }
  }

  Future<void> _generateQR() async {
    if (_courseCodeController.text.isEmpty || _titleController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all details')),
      );
      return;
    }

    setState(() => _isGenerating = true);
    try {
      final user = ref.read(userModelProvider).value;
      if (user == null) throw Exception('User not found');

      // Generate a temporary session ID for token generation
      // The actual session ID will be assigned by Firestore
      final tempSessionId = DateTime.now().millisecondsSinceEpoch.toString();

      // Generate cryptographic rolling token
      final rollingToken = TokenService.generateToken(tempSessionId);

      final session = SessionModel(
        id: '',
        lecturerId: user.id,
        courseCode: _courseCodeController.text.trim(),
        sessionTitle: _titleController.text.trim(),
        startTime: _selectedDateTime,
        endTime: _selectedDateTime.add(Duration(minutes: _durationMinutes)),
        durationMinutes: _durationMinutes,
        createdAt: DateTime.now(),
        sessionCode: _generateSessionCode(),
        rollingToken: rollingToken,
      );

      await ref.read(firestoreServiceProvider).createSession(session);
      setState(() => _isGenerating = false);
    } catch (e) {
      setState(() => _isGenerating = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to generate session: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userModelProvider).value;
    final activeSessionAsync = ref.watch(lecturerActiveSessionProvider(user?.id ?? ''));

    return Scaffold(
      appBar: AppBar(title: const Text('Manage Session')),
      body: activeSessionAsync.when(
        data: (activeSession) {
          if (activeSession != null) {
            return _buildActiveSessionView(activeSession);
          }
          return _buildCreateSessionForm();
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Center(child: Text('Error: $e')),
      ),
    );
  }

  Widget _buildCreateSessionForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _courseCodeController,
            decoration: const InputDecoration(labelText: 'Course Code', hintText: 'SCMS101'),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _titleController,
            decoration: const InputDecoration(labelText: 'Session Title', hintText: 'Lecture 1: Introduction'),
          ),
          const SizedBox(height: 32),
          Text('Schedule', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: 18)),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(DateFormat('MMM dd, yyyy - HH:mm').format(_selectedDateTime)),
            trailing: const Icon(Icons.calendar_month_rounded),
            onTap: _selectDateTime,
          ),
          const SizedBox(height: 32),
          Text('Duration: $_durationMinutes minutes', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: 18)),
          Slider(
            value: _durationMinutes.toDouble(),
            min: 5,
            max: 180,
            divisions: 35,
            label: '$_durationMinutes min',
            onChanged: (val) => setState(() => _durationMinutes = val.toInt()),
          ),
          const SizedBox(height: 48),
          ElevatedButton(
            onPressed: _isGenerating ? null : _generateQR,
            child: _isGenerating 
              ? const CircularProgressIndicator(color: Colors.white) 
              : const Text('Start Session'),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveSessionView(SessionModel session) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(
            session.sessionTitle,
            style: Theme.of(context).textTheme.displayLarge?.copyWith(fontSize: 24),
          ),
          Text(session.courseCode, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 40),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(32),
            ),
            child: QrImageView(
              data: jsonEncode({
                'sessionId': session.id,
                'courseCode': session.courseCode,
                'expiresAt': session.endTime.toIso8601String(),
                'token': session.rollingToken, // Include cryptographic rolling token
              }),
              version: QrVersions.auto,
              size: 260.0,
            ),
          ),
          const SizedBox(height: 40),
          if (session.sessionCode != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Theme.of(context).primaryColor, width: 2),
              ),
              child: Column(
                children: [
                  const Text('MANUAL ACCESS CODE', style: TextStyle(fontSize: 10, letterSpacing: 1.5, color: Colors.grey)),
                  const SizedBox(height: 4),
                  Text(
                    session.sessionCode!,
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, letterSpacing: 8),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 40),
          _buildCountdown(session.endTime),
          const SizedBox(height: 40),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => ref.read(firestoreServiceProvider).endSession(session.id),
            child: const Text('End Session Early'),
          ),
        ],
      ),
    );
  }

  Widget _buildCountdown(DateTime endTime) {
    return StreamBuilder<int>(
      stream: Stream.periodic(const Duration(seconds: 1), (i) {
        final diff = endTime.difference(DateTime.now()).inSeconds;
        return diff > 0 ? diff : 0;
      }),
      builder: (context, snapshot) {
        final seconds = snapshot.data ?? 0;
        final h = seconds ~/ 3600;
        final m = (seconds % 3600) ~/ 60;
        final s = seconds % 60;

        return Column(
          children: [
            Text(
              '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}',
              style: Theme.of(context).textTheme.displayLarge?.copyWith(
                fontSize: 48,
                color: seconds < 300 ? Colors.redAccent : Colors.greenAccent,
              ),
            ),
            const Text('VALIDITY REMAINING', style: TextStyle(letterSpacing: 2, fontSize: 12, color: Colors.grey)),
          ],
        );
      },
    );
  }
}
