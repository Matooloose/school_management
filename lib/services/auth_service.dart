import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<User?> get user => _auth.authStateChanges();

  Future<UserModel?> getUserData(String uid) async {
    try {
      final doc = await _db.collection('users').doc(uid).get();
      if (doc.exists) {
        return UserModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      print('Error getting user data: $e');
      return null;
    }
  }

  Future<UserCredential?> signUp({
    required String email,
    required String password,
    required String name,
    required String studentId,
    required UserRole role,
  }) async {
    try {
      final res = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      
      if (res.user != null) {
        final userModel = UserModel(
          id: res.user!.uid,
          name: name,
          email: email,
          studentId: studentId,
          role: role,
        );
        await _db.collection('users').doc(res.user!.uid).set(userModel.toMap());
      }
      return res;
    } catch (e) {
      print('Signup error: $e');
      rethrow;
    }
  }

  Future<UserCredential?> signIn(String email, String password) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } catch (e) {
      print('Signin error: $e');
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<void> changePassword(String oldPassword, String newPassword) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) throw Exception('User not found');
    
    final cred = EmailAuthProvider.credential(email: user.email!, password: oldPassword);
    await user.reauthenticateWithCredential(cred);
    await user.updatePassword(newPassword);
  }

  Future<void> updateBiometricPreference(String uid, bool enabled) async {
    await _db.collection('users').doc(uid).update({'biometricsEnabled': enabled});
  }

  Future<void> verifyPassword(String email, String password) async {
    try {
      // Re-authenticate the current user with provided credentials
      final currentUser = _auth.currentUser;
      if (currentUser == null) throw Exception('No user currently logged in');

      final credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );

      // This will throw if credentials are invalid
      await currentUser.reauthenticateWithCredential(credential);
    } catch (e) {
      print('Password verification error: $e');
      rethrow;
    }
  }
}
