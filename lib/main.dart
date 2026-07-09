import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'utils/theme.dart';
import 'providers/providers.dart';
import 'screens/login_screen.dart';
import 'screens/student_home.dart';
import 'screens/lecturer_home.dart';
import 'screens/admin_dashboard.dart';
import 'models/models.dart';

import 'screens/notification_wrapper.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (e) {
    print('Firebase initialization failed: $e');
  }

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final userModel = ref.watch(userModelProvider);
    final themeMode = ref.watch(themeModeProvider);
    final primaryColor = ref.watch(primaryColorProvider);
    final backgroundColor = ref.watch(backgroundColorProvider);

    return ChatNotificationWrapper(
      child: MaterialApp(
        title: 'Secure Smart Campus',
        debugShowCheckedModeBanner: false,
        themeMode: themeMode,
        theme: AppTheme.getTheme(primaryColor, Brightness.light, customBackgroundColor: backgroundColor),
        darkTheme: AppTheme.getTheme(primaryColor, Brightness.dark, customBackgroundColor: backgroundColor),
        home: authState.when(
          data: (user) {
            if (user == null) return const LoginScreen();
            return userModel.when(
              data: (model) {
                if (model == null) return const LoginScreen();
                if (model.role == UserRole.admin) return const AdminDashboard();
                if (model.role == UserRole.lecturer) return const LecturerHome();
                return const StudentHome();
              },
              loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
              error: (e, s) => const Scaffold(body: Center(child: Text('Error loading user data'))),
            );
          },
          loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (e, s) => const Scaffold(body: Center(child: Text('Auth error'))),
        ),
      ),
    );
  }
}
