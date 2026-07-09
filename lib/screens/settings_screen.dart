import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/providers.dart';
import '../utils/theme.dart';
import '../models/models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'change_password_screen.dart';
import 'active_sessions_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isUploadingPhoto = false;
  final TextEditingController _passwordController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadProfileImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );

    if (pickedFile != null) {
      setState(() => _isUploadingPhoto = true);
      try {
        final user = ref.read(userModelProvider).value;
        if (user == null) return;

        final imageFile = File(pickedFile.path);
        final profileImageUrl = await ref
            .read(firestoreServiceProvider)
            .uploadProfilePicture(user.id, imageFile);

        final updatedUser = UserModel(
          id: user.id,
          name: user.name,
          email: user.email,
          studentId: user.studentId,
          role: user.role,
          biometricsEnabled: user.biometricsEnabled,
          profileImageUrl: profileImageUrl,
        );

        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.id)
            .update(updatedUser.toMap());

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile picture updated successfully')),
          );
          // Invalidate provider to refresh user data
          ref.invalidate(userModelProvider);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error uploading image: $e')),
          );
        }
      } finally {
        if (mounted) setState(() => _isUploadingPhoto = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userModelProvider).value;
    final themeMode = ref.watch(themeModeProvider);
    final primaryColor = ref.watch(primaryColorProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 20),
        children: [
          _buildProfileHeader(context, user),
          const Divider(height: 40),
          _buildSectionHeader('Account & Personalization'),
          _buildSettingsTile(
            context,
            icon: Icons.person_outline_rounded,
            title: 'Edit Profile',
            subtitle: 'Update your name and details',
            onTap: () => _navigateTo(context, const EditProfileScreen()),
          ),
          _buildSettingsTile(
            context,
            icon: Icons.security_rounded,
            title: 'Security',
            subtitle: 'Reset password and auth settings',
            onTap: () => _navigateTo(context, const SecurityScreen()),
          ),
          const Divider(height: 40),
          _buildSectionHeader('App Experience'),
          SwitchListTile(
            secondary: Icon(themeMode == ThemeMode.dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded, color: primaryColor),
            title: const Text('Dark Mode'),
            subtitle: Text(themeMode == ThemeMode.dark ? 'Switch to light mode' : 'Switch to dark mode'),
            value: themeMode == ThemeMode.dark,
            onChanged: (val) {
              ref.read(themeModeProvider.notifier).state = val ? ThemeMode.dark : ThemeMode.light;
            },
          ),
          _buildSettingsTile(
            context,
            icon: Icons.palette_outlined,
            title: 'App Colors',
            subtitle: 'Customize your primary theme color',
            onTap: () => _navigateTo(context, const ThemeCustomizerScreen()),
          ),
          _buildSettingsTile(
            context,
            icon: Icons.notifications_none_rounded,
            title: 'Notifications',
            subtitle: 'Manage alert preferences',
            onTap: () => _navigateTo(context, const NotificationsSettingsScreen()),
          ),
          const Divider(height: 40),
          _buildSectionHeader('Legal & About'),
          _buildSettingsTile(
            context,
            icon: Icons.description_outlined,
            title: 'Terms & Conditions',
            onTap: () => _navigateTo(context, const LegalScreen(title: 'Terms & Conditions')),
          ),
          _buildSettingsTile(
            context,
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy Policy',
            onTap: () => _navigateTo(context, const LegalScreen(title: 'Privacy Policy')),
          ),
          const SizedBox(height: 40),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: Theme.of(context).colorScheme.error.withValues(alpha: 0.5)),
                foregroundColor: Theme.of(context).colorScheme.error,
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () => ref.read(authServiceProvider).signOut(),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Sign Out'),
            ),
          ),
          const SizedBox(height: 20),
          const Center(child: Text('Version 1.2.0', style: TextStyle(color: Colors.grey, fontSize: 12))),
        ],
      ),
    );
  }

  Widget _buildProfileHeader(BuildContext context, UserModel? user) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          GestureDetector(
            onTap: _isUploadingPhoto ? null : _pickAndUploadProfileImage,
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 35,
                  backgroundColor: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                  backgroundImage: user?.profileImageUrl != null ? NetworkImage(user!.profileImageUrl!) : null,
                  child: user?.profileImageUrl == null 
                    ? Text(user?.name[0].toUpperCase() ?? 'U', style: TextStyle(fontSize: 24, color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold))
                    : null,
                ),
                if (_isUploadingPhoto)
                  Positioned.fill(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).primaryColor),
                    ),
                  )
                else
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.camera_alt_rounded, size: 14, color: Colors.white),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user?.name ?? 'Guest User', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: 20)),
                Text(user?.email ?? '', style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Text(title.toUpperCase(), style: const TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
    );
  }

  Widget _buildSettingsTile(BuildContext context, {required IconData icon, required String title, String? subtitle, required VoidCallback onTap}) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Theme.of(context).primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: Theme.of(context).primaryColor),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: subtitle != null ? Text(subtitle) : null,
      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
      onTap: onTap,
    );
  }

  void _navigateTo(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (context) => screen));
  }
}

// Placeholder for sub-screens
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});
  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _nameController = TextEditingController();
  final _titleController = TextEditingController(); // For lecturer title
  File? _imageFile;
  bool _isLoading = false;

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (pickedFile != null) {
      setState(() => _imageFile = File(pickedFile.path));
    }
  }

  @override
  void initState() {
    super.initState();
    final user = ref.read(userModelProvider).value;
    if (user != null) {
      _nameController.text = user.name;
    }
  }

  Future<void> _updateProfile() async {
    if (_nameController.text.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      final user = ref.read(userModelProvider).value;
      if (user == null) return;

      String? profileImageUrl = user.profileImageUrl;
      if (_imageFile != null) {
        profileImageUrl = await ref.read(firestoreServiceProvider).uploadProfilePicture(user.id, _imageFile!);
      }
      
      final updatedUser = UserModel(
        id: user.id,
        name: _nameController.text.trim(),
        email: user.email,
        studentId: user.studentId,
        role: user.role,
        biometricsEnabled: user.biometricsEnabled,
        profileImageUrl: profileImageUrl,
      );

      await FirebaseFirestore.instance.collection('users').doc(user.id).update(updatedUser.toMap());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated successfully')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            GestureDetector(
              onTap: _pickImage,
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                    backgroundImage: _imageFile != null 
                        ? FileImage(_imageFile!) 
                        : (ref.read(userModelProvider).value?.profileImageUrl != null 
                            ? NetworkImage(ref.read(userModelProvider).value!.profileImageUrl!) as ImageProvider 
                            : null),
                    child: (_imageFile == null && ref.read(userModelProvider).value?.profileImageUrl == null)
                        ? const Icon(Icons.person_outline_rounded, size: 50, color: Colors.grey)
                        : null,
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(color: Theme.of(context).primaryColor, shape: BoxShape.circle),
                      child: const Icon(Icons.camera_alt_rounded, size: 20, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: Icon(Icons.person_outline)),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'Job Title / Academic Rank', prefixIcon: Icon(Icons.work_outline)),
            ),
            const SizedBox(height: 48),
            ElevatedButton(
              onPressed: _isLoading ? null : _updateProfile,
              child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }
}

class SecurityScreen extends ConsumerStatefulWidget {
  const SecurityScreen({super.key});
  @override
  ConsumerState<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends ConsumerState<SecurityScreen> {
  final TextEditingController _passwordController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _showPasswordVerificationDialog(bool enableBiometric) async {
    _passwordController.clear();
    
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Verify Your Password',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Please enter your password to enable biometric authentication.',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Password',
                hintText: '••••••••',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                prefixIcon: const Icon(Icons.lock),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) {
                Navigator.pop(context);
                _verifyPasswordAndEnableBiometric();
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _verifyPasswordAndEnableBiometric();
            },
            child: const Text('Verify & Enable'),
          ),
        ],
      ),
    );
  }

  Future<void> _verifyPasswordAndEnableBiometric() async {
    final password = _passwordController.text.trim();
    
    if (password.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter your password')),
        );
      }
      return;
    }

    try {
      final user = ref.read(userModelProvider).value;
      if (user == null) return;

      // Verify password by re-authenticating
      await ref.read(authServiceProvider).verifyPassword(user.email, password);

      // Password verified successfully - enable biometric
      await ref.read(authServiceProvider).updateBiometricPreference(user.id, true);
      
      // Store password for biometric login
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('stored_email', user.email);
      await prefs.setString('stored_password', password);
      await prefs.setBool('biometric_enabled', true);

      // Refresh user data
      ref.invalidate(userModelProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ Biometric login enabled successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invalid password. Try again: ${e.toString()}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userModelProvider).value;
    final primaryColor = ref.watch(primaryColorProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Security')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          _buildActionItem(
            context,
            icon: Icons.lock_reset_rounded,
            title: 'Change Password',
            subtitle: 'Update your login credentials',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ChangePasswordScreen())),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            secondary: Icon(Icons.fingerprint_rounded, color: primaryColor),
            title: const Text('Biometric Login'),
            subtitle: const Text('Enable fingerprint or face recognition'),
            value: user?.biometricsEnabled ?? false,
            onChanged: (val) {
              if (user != null) {
                if (val) {
                  // Enabling biometric - require password verification
                  _showPasswordVerificationDialog(true);
                } else {
                  // Disabling biometric - no password needed
                  ref.read(authServiceProvider).updateBiometricPreference(user.id, false);
                  ref.invalidate(userModelProvider);
                  
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Biometric login disabled')),
                  );
                }
              }
            },
          ),
          const Divider(height: 32),
          _buildActionItem(
            context,
            icon: Icons.history_edu_rounded,
            title: 'Login Sessions',
            subtitle: 'Manage devices where you are logged in',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ActiveSessionsScreen())),
          ),
        ],
      ),
    );
  }

  Widget _buildActionItem(BuildContext context, {required IconData icon, required String title, required String subtitle, VoidCallback? onTap}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: ListTile(
        leading: Icon(icon, color: Theme.of(context).primaryColor),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}

class ThemeCustomizerScreen extends ConsumerWidget {
  const ThemeCustomizerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentPrimary = ref.watch(primaryColorProvider);
    final currentBackground = ref.watch(backgroundColorProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('App Appearance')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          _buildHeader('Primary Color', 'Customize the main accent color'),
          _buildColorGrid(
            context,
            ref,
            selectedColor: currentPrimary,
            onSelect: (color) => ref.read(primaryColorProvider.notifier).state = color,
            colors: AppTheme.availableColors,
          ),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildHeader('Background Color', 'Override the default background'),
              TextButton(
                onPressed: () => ref.read(backgroundColorProvider.notifier).state = null,
                child: const Text('Reset'),
              ),
            ],
          ),
          _buildColorGrid(
            context,
            ref,
            selectedColor: currentBackground,
            onSelect: (color) => ref.read(backgroundColorProvider.notifier).state = color,
            colors: [
              const Color(0xFF0F172A), // Slate Dark
              const Color(0xFF1E1B4B), // Indigo Dark
              const Color(0xFF064E3B), // Emerald Dark
              const Color(0xFF450A0A), // Red Dark
              const Color(0xFFF1F5F9), // Slate Light
              const Color(0xFFF0F9FF), // Sky Light
              const Color(0xFFF0FDF4), // Green Light
              const Color(0xFFFFF7ED), // Orange Light
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text(subtitle, style: const TextStyle(color: Colors.grey)),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildColorGrid(BuildContext context, WidgetRef ref, {required Color? selectedColor, required Function(Color) onSelect, required List<Color> colors}) {
    // Check if the selected color is one of the presets
    final isPresetSelected = colors.any((c) => c.value == selectedColor?.value);

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 5, // Slightly more columns for the picker
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
      ),
      itemCount: colors.length + 1, // +1 for the picker
      itemBuilder: (context, index) {
        if (index == colors.length) {
          // The Custom Picker Button
          final isCustomSelected = selectedColor != null && !isPresetSelected;
          return GestureDetector(
            onTap: () => _showColorPicker(context, selectedColor ?? Colors.blue, onSelect),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isCustomSelected ? Colors.white : Colors.black12,
                  width: 3,
                ),
                gradient: const SweepGradient(
                  colors: [Colors.red, Colors.yellow, Colors.green, Colors.blue, Colors.purple, Colors.red],
                ),
                boxShadow: [
                  if (isCustomSelected) 
                    BoxShadow(color: selectedColor.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: isCustomSelected ? const Icon(Icons.check, color: Colors.white) : const Icon(Icons.colorize_rounded, color: Colors.white, size: 20),
            ),
          );
        }

        final color = colors[index];
        final isSelected = selectedColor?.value == color.value;
        return GestureDetector(
          onTap: () => onSelect(color),
          child: Container(
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? Colors.white : Colors.black12,
                width: 3,
              ),
              boxShadow: [
                if (isSelected) 
                  BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, 4)),
              ],
            ),
            child: isSelected ? const Icon(Icons.check, color: Colors.white) : null,
          ),
        );
      },
    );
  }

  void _showColorPicker(BuildContext context, Color initialColor, Function(Color) onColorChanged) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pick a color'),
        content: SingleChildScrollView(
          child: ColorPicker(
            pickerColor: initialColor,
            onColorChanged: onColorChanged,
            pickerAreaHeightPercent: 0.8,
          ),
        ),
        actions: [
          TextButton(
            child: const Text('Done'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class NotificationsSettingsScreen extends ConsumerStatefulWidget {
  const NotificationsSettingsScreen({super.key});
  @override
  ConsumerState<NotificationsSettingsScreen> createState() => _NotificationsSettingsScreenState();
}

class _NotificationsSettingsScreenState extends ConsumerState<NotificationsSettingsScreen> {
  bool _pushEnabled = true;
  bool _attendanceAlerts = true;
  bool _securityAlerts = true;

  @override
  Widget build(BuildContext context) {
    final primaryColor = ref.watch(primaryColorProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SwitchListTile(
            activeColor: primaryColor,
            title: const Text('Push Notifications'),
            subtitle: const Text('Receive alerts on your device'),
            value: _pushEnabled,
            onChanged: (val) => setState(() => _pushEnabled = val),
          ),
          const Divider(),
          SwitchListTile(
            activeColor: primaryColor,
            title: const Text('Attendance Alerts'),
            subtitle: const Text('Notify when a session starts or ends'),
            value: _attendanceAlerts,
            onChanged: (val) => setState(() => _attendanceAlerts = val),
          ),
          SwitchListTile(
            activeColor: primaryColor,
            title: const Text('Security Alerts'),
            subtitle: const Text('Notify about suspicious scan attempts'),
            value: _securityAlerts,
            onChanged: (val) => setState(() => _securityAlerts = val),
          ),
        ],
      ),
    );
  }
}

class LegalScreen extends StatelessWidget {
  final String title;
  const LegalScreen({super.key, required this.title});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: Text('Placeholder text for Legal content. In a real application, this would contain the formal Terms and Privacy Policy agreements for the Secure Smart Campus system.'),
      ),
    );
  }
}
