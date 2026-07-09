import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:local_auth/local_auth.dart';
import '../providers/providers.dart';
import '../models/models.dart';
import '../services/token_service.dart';
import 'dart:convert';

class QRScanScreen extends ConsumerStatefulWidget {
  const QRScanScreen({super.key});

  @override
  ConsumerState<QRScanScreen> createState() => _QRScanScreenState();
}

class _QRScanScreenState extends ConsumerState<QRScanScreen> {
  final LocalAuthentication auth = LocalAuthentication();
  bool _isAuthenticated = false;
  bool _isProcessing = false;
  bool _biometricAvailable = true;
  String? _scanStatus;
  DateTime? _scanStartTime;
  final TextEditingController _studentNumberController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initializeBiometric();
  }

  @override
  void dispose() {
    _studentNumberController.dispose();
    super.dispose();
  }

  Future<void> _initializeBiometric() async {
    try {
      final user = ref.read(userModelProvider).value;
      if (user != null && !user.biometricsEnabled) {
        setState(() {
          _isAuthenticated = true; // Skip to scan
          _biometricAvailable = false;
        });
        return;
      }

      final bool canCheckBiometrics = await auth.canCheckBiometrics;
      final bool isDeviceSupported = await auth.isDeviceSupported();
      
      if (!canCheckBiometrics && !isDeviceSupported) {
        setState(() => _biometricAvailable = false);
        _showBiometricUnavailableDialog();
        return;
      }

      await _authenticate();
    } catch (e) {
      print('Biometric init error: $e');
      setState(() => _biometricAvailable = false);
      _showBiometricUnavailableDialog();
    }
  }

  Future<void> _authenticate() async {
    try {
      final bool didAuthenticate = await auth.authenticate(
        localizedReason: 'Please authenticate to record your attendance',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
      setState(() {
        _isAuthenticated = didAuthenticate;
      });
      if (!didAuthenticate && mounted) {
        _showAuthFailedDialog();
      }
    } catch (e) {
      print('Auth error: $e');
      if (mounted && _biometricAvailable) {
        _showAuthFailedDialog();
      }
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (!_isAuthenticated || _isProcessing) return;

    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isNotEmpty) {
      setState(() {
        _isProcessing = true;
        _scanStartTime = DateTime.now();
        _scanStatus = 'Processing scan...';
      });

      final String? code = barcodes.first.rawValue;
      if (code != null) {
        try {
          // Decode QR data
          final Map<String, dynamic> data = jsonDecode(code);
          final String sessionId = data['sessionId'] ?? '';
          final String expiresAtStr = data['expiresAt'] ?? '';
          final String? rollingToken = data['token']; // Extract rolling token

          // Validate QR data
          if (sessionId.isEmpty) {
            throw Exception('Invalid QR code: missing session ID');
          }

          // Check expiration
          final expiresAt = DateTime.tryParse(expiresAtStr);
          if (expiresAt == null) {
            throw Exception('Invalid QR code: cannot parse expiration');
          }

          if (DateTime.now().isAfter(expiresAt)) {
            throw Exception('QR code has expired. Session ended at ${expiresAt.toString()}');
          }

          // Validate cryptographic rolling token (if present)
          if (rollingToken != null && rollingToken.isNotEmpty) {
            setState(() => _scanStatus = 'Validating security token...');
            
            if (!TokenService.validateToken(rollingToken)) {
              throw Exception('Security token validation failed. The QR code may have been tampered with or has expired.');
            }
          }

          setState(() => _scanStatus = 'Verifying session...');

          final user = ref.read(userModelProvider).value;
          if (user == null) throw Exception('User not found. Please login again.');

          // Create attendance record with token info for audit
          final attendance = AttendanceModel(
            id: '',
            sessionId: sessionId,
            studentId: user.id,
            studentName: user.name,
            timestamp: DateTime.now(),
          );

          setState(() => _scanStatus = 'Recording attendance...');
          // Pass token for server-side validation
          await ref.read(firestoreServiceProvider).recordAttendanceWithToken(
            attendance,
            rollingToken,
          );

          // Calculate performance time
          final duration = DateTime.now().difference(_scanStartTime!);

          if (mounted) {
            _showSuccessDialog(duration);
          }
        } catch (e) {
          if (mounted) {
            _showErrorDialog(e.toString());
          }
        }
      }

      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _showSuccessDialog(Duration duration) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Icon(Icons.check_circle, color: Colors.green, size: 64),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Attendance Recorded!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Response time: ${duration.inMilliseconds}ms',
                style: const TextStyle(fontSize: 12, color: Colors.green),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context); // Close dialog
              Navigator.pop(context); // Back to home
            },
            child: const Text('Back to Home'),
          ),
        ],
      ),
    );
  }

  void _showErrorDialog(String error) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Icon(Icons.error_outline, color: Colors.red, size: 64),
        content: Text(
          error,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              if (error.contains('Duplicate')) {
                Navigator.pop(context); // Go back if duplicate
              }
            },
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  void _showAuthFailedDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Icon(Icons.lock, color: Colors.orange, size: 64),
        content: const Text(
          'Biometric authentication failed. Please try again.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('Back'),
          ),
        ],
      ),
    );
  }

  void _showBiometricUnavailableDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Icon(Icons.info_outline, color: Colors.blue, size: 64),
        content: const Text(
          'Biometric authentication is not available on this device.\n\nPlease enter your student number to verify your identity.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _showStudentNumberVerificationDialog();
            },
            child: const Text('Enter Student Number'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  Future<void> _showStudentNumberVerificationDialog() async {
    _studentNumberController.clear();
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Student Verification',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Enter your student ID to verify your identity:',
              style: TextStyle(fontSize: 14, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _studentNumberController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Student ID',
                hintText: 'e.g. 2024001',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                prefixIcon: const Icon(Icons.card_membership),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              textInputAction: TextInputAction.done,
              onSubmitted: (value) {
                Navigator.pop(context);
                _verifyStudentNumber(value);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context); // Back to home
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final studentNumber = _studentNumberController.text.trim();
              if (studentNumber.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter your student ID')),
                );
                return;
              }
              Navigator.pop(context);
              _verifyStudentNumber(studentNumber);
            },
            child: const Text('Verify'),
          ),
        ],
      ),
    );
  }

  Future<void> _verifyStudentNumber(String enteredStudentNumber) async {
    try {
      final user = ref.read(userModelProvider).value;
      
      if (user == null) {
        _showErrorDialog('User not found. Please login again.');
        return;
      }

      // Verify student ID matches
      if (user.studentId != enteredStudentNumber) {
        _showErrorDialog('Student ID does not match your account. Please try again.');
        await Future.delayed(const Duration(seconds: 2));
        _showStudentNumberVerificationDialog();
        return;
      }

      // Verification successful
      setState(() {
        _isAuthenticated = true;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ Identity verified. You can now scan the QR code.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      _showErrorDialog('Verification error: ${e.toString()}');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Scan QR Code')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Scan QR Code')),
      body: Stack(
        children: [
          MobileScanner(
            onDetect: _onDetect,
          ),
          // Scan frame
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 20,
                  )
                ],
              ),
            ),
          ),
          // Instructions
          Positioned(
            bottom: 40,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.info_outline, color: Colors.white),
                  const SizedBox(height: 8),
                  const Text(
                    'Position the QR code within the frame',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  if (_scanStatus != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _scanStatus!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.greenAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ]
                ],
              ),
            ),
          ),
          // Processing indicator
          if (_isProcessing)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.3),
                child: const Center(
                  child: CircularProgressIndicator(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
