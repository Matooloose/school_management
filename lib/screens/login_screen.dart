import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/providers.dart';
import 'register_screen.dart';
import '../utils/device_utils.dart';
import 'package:local_auth/local_auth.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  Future<void> _login() async {
    setState(() => _isLoading = true);
    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text.trim();
      
      final res = await ref.read(authServiceProvider).signIn(email, password);
      
      if (res?.user != null && mounted) {
        // Store credentials for biometric login
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('stored_email', email);
        await prefs.setString('stored_password', password);
        await prefs.setBool('biometric_enabled', true);
        
        final deviceInfo = await DeviceUtils.getDeviceInfo();
        await ref.read(firestoreServiceProvider).logSession(
          res!.user!.uid,
          deviceName: deviceInfo['name']!,
          os: deviceInfo['os']!,
        );

        // Invalidate providers to trigger automatic navigation
        ref.invalidate(authStateProvider);
        ref.invalidate(userModelProvider);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Login failed: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loginWithBiometrics() async {
    final localAuth = LocalAuthentication();
    setState(() => _isLoading = true);
    try {
      // Check if biometric is available
      final bool canAuthenticate = await localAuth.canCheckBiometrics || await localAuth.isDeviceSupported();
      if (!canAuthenticate) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Biometric authentication not available on this device')),
          );
        }
        return;
      }

      // Get stored credentials
      final prefs = await SharedPreferences.getInstance();
      final storedEmail = prefs.getString('stored_email');
      final storedPassword = prefs.getString('stored_password');
      final biometricEnabled = prefs.getBool('biometric_enabled') ?? false;

      if (!biometricEnabled || storedEmail == null || storedPassword == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please sign in with email/password first to enable biometric login')),
          );
        }
        return;
      }

      // Authenticate with biometric
      final bool didAuthenticate = await localAuth.authenticate(
        localizedReason: 'Securely unlock your campus account',
        options: const AuthenticationOptions(stickyAuth: true, biometricOnly: true),
      );

      if (didAuthenticate && mounted) {
        // Biometric successful - sign in with stored credentials
        try {
          final res = await ref.read(authServiceProvider).signIn(
            storedEmail,
            storedPassword,
          );

          if (res?.user != null && mounted) {
            // Log session
            final deviceInfo = await DeviceUtils.getDeviceInfo();
            await ref.read(firestoreServiceProvider).logSession(
              res!.user!.uid,
              deviceName: deviceInfo['name']!,
              os: deviceInfo['os']!,
            );

            if (mounted) {
              // Show success message
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('✓ Face detected! Welcome back.'),
                  backgroundColor: Colors.green,
                  duration: Duration(seconds: 1),
                ),
              );
              
              // Invalidate providers to trigger UI rebuild and auto-navigation
              ref.invalidate(authStateProvider);
              ref.invalidate(userModelProvider);
            }
          }
        } catch (signInError) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Sign in failed: ${signInError.toString()}')),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        print('Biometric error: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Authentication failed: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  Icons.lock_person_rounded,
                  size: 40,
                  color: Theme.of(context).primaryColor,
                ),
              ),
              const SizedBox(height: 32),
              Text(
                'Welcome Back',
                style: Theme.of(context).textTheme.displayLarge?.copyWith(fontSize: 32),
              ),
              const SizedBox(height: 8),
              Text(
                'Securely track your campus attendance',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 48),
              TextField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Email Address',
                  hintText: 'student@ump.edu.my',
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _passwordController,
                decoration: InputDecoration(
                  labelText: 'Password',
                  hintText: '••••••••',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_off : Icons.visibility,
                      color: Colors.grey,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                ),
                obscureText: _obscurePassword,
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _isLoading ? null : _login,
                child: _isLoading 
                  ? const CircularProgressIndicator(color: Colors.white) 
                  : const Text('Sign In'),
              ),
              const SizedBox(height: 16),
              Center(
                child: IconButton(
                  icon: const Icon(Icons.fingerprint_rounded, size: 48),
                  color: Theme.of(context).primaryColor,
                  onPressed: _loginWithBiometrics,
                  tooltip: 'Login with Biometrics',
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                   Text(
                    "Don't have an account? ",
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const RegisterScreen()),
                      );
                    },
                    child: const Text('Sign Up'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
