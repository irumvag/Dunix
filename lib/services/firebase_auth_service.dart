import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/user_model.dart';
import '../core/errors/app_exception.dart';
import 'auth_service.dart';

class FirebaseAuthService implements AuthService {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  /// Detects whether the input looks like a phone number (not an email).
  bool _isPhone(String input) =>
      RegExp(r'^\+?[0-9]{9,15}$').hasMatch(input.trim());

  /// If [emailOrPhone] is a phone number, look up the account email in Firestore.
  Future<String> _resolveEmail(String emailOrPhone) async {
    if (!_isPhone(emailOrPhone)) return emailOrPhone;
    final snap = await _db
        .collection('users')
        .where('phone', isEqualTo: emailOrPhone.trim())
        .limit(1)
        .get();
    if (snap.docs.isEmpty) throw AppException.accountNotFound();
    return snap.docs.first.data()['email'] as String;
  }

  @override
  Future<({UserModel user, String token, String refreshToken})> login(
      String emailOrPhone, String password) async {
    try {
      final email = await _resolveEmail(emailOrPhone);
      final cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final token = await cred.user!.getIdToken() ?? '';
      final doc = await _db.collection('users').doc(cred.user!.uid).get();
      if (!doc.exists) throw AppException.unauthorized();
      final user = UserModel.fromJson({'id': cred.user!.uid, ...doc.data()!});
      return (user: user, token: token, refreshToken: '');
    } on FirebaseAuthException catch (e) {
      final code = e.code.toLowerCase().replaceAll('-', '_');
      if (code == 'user_not_found') {
        throw AppException.accountNotFound();
      } else if (code == 'user_disabled') {
        throw AppException.accountDisabled();
      } else if (code == 'invalid_email') {
        throw AppException.invalidEmail();
      } else if (code == 'wrong_password' ||
          code == 'invalid_credential' ||
          code == 'invalid_login_credentials') {
        // Firebase merges wrong-password + no-account into one code on newer
        // SDK versions. Try to distinguish by checking if the email exists.
        // If we can't tell, show a clear combined message.
        throw AppException.unauthorized();
      }
      throw AppException(e.message ?? 'Sign in failed. Please try again.');
    }
  }

  @override
  Future<({UserModel user, String token, String refreshToken})>
      signInWithGoogle() async {
    try {
      final googleUser = await GoogleSignIn.instance.authenticate();
      final idToken = googleUser.authentication.idToken;
      final credential = GoogleAuthProvider.credential(idToken: idToken);

      final userCredential = await _auth.signInWithCredential(credential);
      final uid = userCredential.user!.uid;
      final token = await userCredential.user!.getIdToken() ?? '';

      final doc = await _db.collection('users').doc(uid).get();
      UserModel user;
      if (doc.exists) {
        user = UserModel.fromJson({'id': uid, ...doc.data()!});
      } else {
        // New Google user — create profile with default role=user
        final now = DateTime.now();
        user = UserModel(
          id: uid,
          name: userCredential.user!.displayName ?? googleUser.displayName ?? 'User',
          email: userCredential.user!.email ?? googleUser.email,
          phone: null,
          role: UserRole.user,
          createdAt: now,
        );
        final data = user.toJson()..remove('id');
        await _db.collection('users').doc(uid).set(data);
      }
      return (user: user, token: token, refreshToken: '');
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw AppException('Google sign-in cancelled.');
      }
      throw AppException(e.description ?? 'Google sign-in failed.');
    } on FirebaseAuthException catch (e) {
      throw AppException(e.message ?? 'Google sign-in failed');
    }
  }

  @override
  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw AppException(e.message ?? 'Failed to send reset email');
    }
  }

  @override
  Future<void> updateProfile(
    String uid,
    String name,
    String? phone, {
    String? businessName,
    String? businessRegistrationNumber,
  }) async {
    final data = <String, dynamic>{'name': name};
    if (phone != null) data['phone'] = phone;
    if (businessName != null) data['businessName'] = businessName;
    if (businessRegistrationNumber != null) {
      data['businessRegistrationNumber'] = businessRegistrationNumber;
    }
    await _db.collection('users').doc(uid).update(data);
  }

  @override
  Future<({UserModel user, String token, String refreshToken})> register(
    String name,
    String email,
    String password,
    String? phone,
    UserRole role, {
    String? businessName,
    String? businessRegistrationNumber,
    String? businessDocumentUrl,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final uid = cred.user!.uid;
      final now = DateTime.now();
      final user = UserModel(
        id: uid,
        name: name,
        email: email,
        phone: phone,
        role: role,
        ownerStatus: role == UserRole.owner ? OwnerStatus.pending : null,
        createdAt: now,
        businessName: businessName,
        businessRegistrationNumber: businessRegistrationNumber,
        businessDocumentUrl: businessDocumentUrl,
        businessDocumentUploadedAt:
            businessDocumentUrl != null ? now : null,
      );
      final data = user.toJson()..remove('id');
      await _db.collection('users').doc(uid).set(data);
      final token = await cred.user!.getIdToken() ?? '';
      return (user: user, token: token, refreshToken: '');
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') throw AppException.emailTaken();
      throw AppException(e.message ?? 'Registration failed');
    }
  }

  @override
  Future<void> saveFcmToken(String fcmToken) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    await _db.collection('users').doc(uid).update({'fcmToken': fcmToken});
  }
}
