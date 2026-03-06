import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:vyapar_book/model/auth_user.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth,
        _firestore = firestore;

  final FirebaseAuth? _auth;
  final FirebaseFirestore? _firestore;
  final Random _random = Random.secure();

  bool _isLoading = false;
  bool _isPasswordHidden = true;
  AuthUser? _currentUser;
  String? _errorMessage;

  bool get isLoading => _isLoading;
  bool get isPasswordHidden => _isPasswordHidden;
  AuthUser? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  String? get errorMessage => _errorMessage;

  FirebaseAuth get _authClient => _auth ?? FirebaseAuth.instance;
  FirebaseFirestore get _firestoreClient =>
      _firestore ?? FirebaseFirestore.instance;

  void togglePasswordVisibility() {
    _isPasswordHidden = !_isPasswordHidden;
    notifyListeners();
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    if (email.trim().isEmpty || password.isEmpty) {
      _setError('Email and password are required.');
      return false;
    }

    _setError(null);
    _setLoading(true);

    try {
      final credential = await _authClient.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final uid = credential.user?.uid;
      if (uid == null) {
        _setError('Unable to authenticate user.');
        return false;
      }

      final userSnapshot =
          await _firestoreClient.collection('users').doc(uid).get();
      if (!userSnapshot.exists || userSnapshot.data() == null) {
        await _authClient.signOut();
        _setError('User profile not found. Please register first.');
        return false;
      }

      _currentUser = AuthUser.fromMap(
        uid: uid,
        map: userSnapshot.data()!,
      );
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _setError(_mapAuthError(e));
      return false;
    } on FirebaseException catch (e) {
      _setError(e.message ?? 'Unable to fetch user profile.');
      return false;
    } catch (_) {
      _setError('Something went wrong during login.');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> register({
    required String organizationName,
    required String ownerName,
    required String email,
    required String phone,
    required String password,
  }) async {
    if (organizationName.trim().isEmpty ||
        ownerName.trim().isEmpty ||
        email.trim().isEmpty ||
        phone.trim().isEmpty ||
        password.isEmpty) {
      _setError('All fields are required.');
      return false;
    }

    _setError(null);
    _setLoading(true);

    User? createdUser;
    try {
      final credential = await _authClient.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      createdUser = credential.user;
      final uid = createdUser?.uid;
      if (uid == null) {
        _setError('Unable to create user account.');
        return false;
      }

      final vyaparId = await _generateUniqueVyaparId();
      final cleanedPhone = phone.trim();

      final userData = <String, dynamic>{
        'uid': uid,
        'vyaparId': vyaparId,
        'organizationName': organizationName.trim(),
        'ownerName': ownerName.trim(),
        'email': email.trim(),
        'phone': cleanedPhone,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      await _firestoreClient.collection('users').doc(uid).set(userData);

      _currentUser = AuthUser(
        uid: uid,
        vyaparId: vyaparId,
        organizationName: organizationName.trim(),
        ownerName: ownerName.trim(),
        email: email.trim(),
        phone: cleanedPhone,
      );
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _setError(_mapAuthError(e));
      return false;
    } on FirebaseException catch (e) {
      if (createdUser != null) {
        await createdUser.delete();
      }
      _setError(e.message ?? 'Unable to save user profile.');
      return false;
    } catch (_) {
      if (createdUser != null) {
        await createdUser.delete();
      }
      _setError('Something went wrong during registration.');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> logout() async {
    await _authClient.signOut();
    _currentUser = null;
    notifyListeners();
  }

  Future<String> _generateUniqueVyaparId() async {
    const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    const numbers = '0123456789';

    for (var attempt = 0; attempt < 500; attempt++) {
      final letterPart = List.generate(
        3,
        (_) => letters[_random.nextInt(letters.length)],
      ).join();
      final numberPart = List.generate(
        4,
        (_) => numbers[_random.nextInt(numbers.length)],
      ).join();
      final candidate = '$letterPart$numberPart';

      final existing = await _firestoreClient
          .collection('users')
          .where('vyaparId', isEqualTo: candidate)
          .limit(1)
          .get();

      if (existing.docs.isEmpty) {
        return candidate;
      }
    }

    throw FirebaseException(
      plugin: 'cloud_firestore',
      message: 'Unable to generate unique Vyapar ID.',
    );
  }

  String _mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
        return 'No account found for this email.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'This email is already registered.';
      case 'weak-password':
        return 'Password is too weak.';
      case 'operation-not-allowed':
        return 'Email/password login is not enabled in Firebase.';
      default:
        return e.message ?? 'Authentication failed.';
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String? value) {
    _errorMessage = value;
    notifyListeners();
  }
}
