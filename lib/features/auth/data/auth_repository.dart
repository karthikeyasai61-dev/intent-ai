import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:regain_ai/features/auth/domain/student_profile.dart';

/// Handles Firebase Authentication and `users/{uid}` profile persistence.
class AuthRepository {
  AuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  bool _googleInitialized = false;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _firestore.collection('users').doc(uid);

  Stream<StudentProfile?> watchProfile(String uid) {
    return _userDoc(uid).snapshots().map((snap) {
      if (!snap.exists) return null;
      return StudentProfile.fromFirestore(snap);
    });
  }

  Future<StudentProfile?> fetchProfile(String uid) async {
    final snap = await _userDoc(uid).get();
    if (!snap.exists) return null;
    return StudentProfile.fromFirestore(snap);
  }

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<UserCredential> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user;
    if (user != null) {
      final profile = StudentProfile.empty(
        uid: user.uid,
        email: user.email ?? email.trim(),
      );
      await _userDoc(user.uid).set(profile.toFirestore(isNew: true));
    }
    return cred;
  }

  Future<UserCredential> signInWithGoogle() async {
    if (!_googleInitialized) {
      await GoogleSignIn.instance.initialize();
      _googleInitialized = true;
    }

    final googleAccount = await GoogleSignIn.instance.authenticate();
    final googleAuth = googleAccount.authentication;
    if (googleAuth.idToken == null) {
      throw FirebaseAuthException(
        code: 'missing-id-token',
        message: 'Google Sign-In did not return an ID token.',
      );
    }

    final credential = GoogleAuthProvider.credential(
      idToken: googleAuth.idToken,
    );
    final userCred = await _auth.signInWithCredential(credential);
    final user = userCred.user;
    if (user != null) {
      final existing = await fetchProfile(user.uid);
      if (existing == null) {
        final profile = StudentProfile.empty(
          uid: user.uid,
          email: user.email ?? '',
        ).copyWith(name: user.displayName ?? '');
        await _userDoc(user.uid).set(profile.toFirestore(isNew: true));
      }
    }
    return userCred;
  }

  Future<void> saveOnboarding(StudentProfile profile) async {
    final existing = await _userDoc(profile.uid).get();
    await _userDoc(profile.uid).set(
      profile.copyWith(onboardingComplete: true).toFirestore(
            isNew: !existing.exists,
          ),
      SetOptions(merge: true),
    );
  }

  Future<void> updateProfile(StudentProfile profile) async {
    await _userDoc(profile.uid).set(
      profile.toFirestore(),
      SetOptions(merge: true),
    );
  }

  Future<void> signOut() async {
    await _auth.signOut();
    if (_googleInitialized) {
      await GoogleSignIn.instance.signOut();
    }
  }
}
