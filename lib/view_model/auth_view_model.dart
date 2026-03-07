import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:vyapar_book/model/auth_user.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth,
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

  Future<bool> login({required String email, required String password}) async {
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

      final loaded = await _loadAndValidateUser(uid: uid);
      if (!loaded) {
        await _authClient.signOut();
        return false;
      }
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
    final normalizedPhone = phone.trim();
    if (organizationName.trim().isEmpty ||
        ownerName.trim().isEmpty ||
        email.trim().isEmpty ||
        normalizedPhone.isEmpty ||
        password.isEmpty) {
      _setError('All fields are required.');
      return false;
    }
    if (!RegExp(r'^\+91[6-9][0-9]{9}$').hasMatch(normalizedPhone)) {
      _setError('Phone must be a valid +91 Indian mobile number.');
      return false;
    }

    _setError(null);
    _setLoading(true);

    User? createdUser;
    try {
      final cleanedEmail = email.trim();
      final cleanedPhone = normalizedPhone;

      if (await _isFieldTaken('email', cleanedEmail)) {
        _setError('This email is already registered.');
        return false;
      }
      if (await _isFieldTaken('phone', cleanedPhone)) {
        _setError('This phone number is already registered.');
        return false;
      }

      final credential = await _authClient.createUserWithEmailAndPassword(
        email: cleanedEmail,
        password: password,
      );
      createdUser = credential.user;
      final uid = createdUser?.uid;
      if (uid == null) {
        _setError('Unable to create user account.');
        return false;
      }

      final vyaparId = await _generateUniqueVyaparId();

      final userData = <String, dynamic>{
        'uid': uid,
        'vyaparId': vyaparId,
        'organizationName': organizationName.trim(),
        'ownerName': ownerName.trim(),
        'email': cleanedEmail,
        'phone': cleanedPhone,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      await _firestoreClient.collection('users').doc(uid).set(userData);
      return _loadAndValidateUser(uid: uid);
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

  Future<bool> saveProfileDetails({
    required String documentPrefix,
    required String gstState,
    required String gstStateCode,
    required String gstNumber,
    required String bankName,
    required String bankAccountNumber,
    required String bankAccountHolderName,
    required String bankIfscCode,
    required String bankBranch,
    String? companyLogoBase64,
    String? companyLogoFileName,
  }) async {
    final activeUser = _currentUser;
    if (activeUser == null) {
      _setError('No active user profile found.');
      return false;
    }

    final cleanedPrefix = documentPrefix.trim().toUpperCase();
    final cleanedGstState = gstState.trim();
    final cleanedGstStateCode = gstStateCode.trim();
    final cleanedGstNumber = gstNumber.trim().toUpperCase();
    final cleanedBankName = bankName.trim();
    final cleanedBankAccountNumber = bankAccountNumber.trim();
    final cleanedBankAccountHolderName = bankAccountHolderName.trim();
    final cleanedBankIfscCode = bankIfscCode.trim().toUpperCase();
    final cleanedBankBranch = bankBranch.trim();
    final cleanedCompanyLogoBase64 = companyLogoBase64?.trim();
    final cleanedCompanyLogoFileName = companyLogoFileName?.trim();

    _setError(null);
    _setLoading(true);

    try {
      final payload = <String, dynamic>{
        'documentPrefix': cleanedPrefix,
        'gstState': cleanedGstState,
        'gstStateCode': cleanedGstStateCode,
        'gstNumber': cleanedGstNumber,
        'bankName': cleanedBankName,
        'bankAccountNumber': cleanedBankAccountNumber,
        'bankAccountHolderName': cleanedBankAccountHolderName,
        'bankIfscCode': cleanedBankIfscCode,
        'bankBranch': cleanedBankBranch,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (cleanedCompanyLogoBase64 != null &&
          cleanedCompanyLogoBase64.isNotEmpty) {
        payload['companyLogoBase64'] = cleanedCompanyLogoBase64;
      }
      if (cleanedCompanyLogoFileName != null &&
          cleanedCompanyLogoFileName.isNotEmpty) {
        payload['companyLogoFileName'] = cleanedCompanyLogoFileName;
      }

      await _firestoreClient
          .collection('users')
          .doc(activeUser.uid)
          .set(payload, SetOptions(merge: true));

      _currentUser = activeUser.copyWith(
        documentPrefix: cleanedPrefix,
        gstState: cleanedGstState,
        gstStateCode: cleanedGstStateCode,
        gstNumber: cleanedGstNumber,
        bankName: cleanedBankName,
        bankAccountNumber: cleanedBankAccountNumber,
        bankAccountHolderName: cleanedBankAccountHolderName,
        bankIfscCode: cleanedBankIfscCode,
        bankBranch: cleanedBankBranch,
        companyLogoBase64: cleanedCompanyLogoBase64,
        companyLogoFileName: cleanedCompanyLogoFileName,
      );
      notifyListeners();
      return true;
    } on FirebaseException catch (e) {
      _setError(e.message ?? 'Unable to save profile details.');
      return false;
    } catch (_) {
      _setError('Something went wrong while saving profile details.');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> restoreActiveSession() async {
    _setError(null);
    try {
      final activeUser = await _getActiveUser();
      if (activeUser == null) {
        _currentUser = null;
        notifyListeners();
        return false;
      }

      final loaded = await _loadAndValidateUser(uid: activeUser.uid);
      if (!loaded) {
        await _authClient.signOut();
        _currentUser = null;
        notifyListeners();
        return false;
      }
      return true;
    } catch (_) {
      _currentUser = null;
      notifyListeners();
      return false;
    }
  }

  Future<User?> _getActiveUser() async {
    final current = _authClient.currentUser;
    if (current != null) {
      return current;
    }

    try {
      await Future.any<void>([
        _authClient
            .authStateChanges()
            .where((user) => user != null)
            .cast<User>()
            .first
            .then((_) {}),
        Future<void>.delayed(const Duration(milliseconds: 800)),
      ]);
      return _authClient.currentUser;
    } catch (_) {
      return _authClient.currentUser;
    }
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

  Future<bool> _loadAndValidateUser({required String uid}) async {
    final userSnapshot = await _firestoreClient
        .collection('users')
        .doc(uid)
        .get();
    final data = userSnapshot.data();
    if (!userSnapshot.exists || data == null) {
      _setError('User profile not found. Please register first.');
      return false;
    }

    final email = (data['email'] ?? '').toString().trim();
    final phone = (data['phone'] ?? '').toString().trim();
    final vyaparId = (data['vyaparId'] ?? '').toString().trim();

    if (email.isEmpty || phone.isEmpty || vyaparId.isEmpty) {
      _setError('User profile is incomplete.');
      return false;
    }

    final emailUnique = await _isUniqueFieldForUser(
      field: 'email',
      value: email,
      uid: uid,
    );
    if (!emailUnique) {
      _setError('Email is already used by another account.');
      return false;
    }

    final phoneUnique = await _isUniqueFieldForUser(
      field: 'phone',
      value: phone,
      uid: uid,
    );
    if (!phoneUnique) {
      _setError('Phone is already used by another account.');
      return false;
    }

    final vyaparIdUnique = await _isUniqueFieldForUser(
      field: 'vyaparId',
      value: vyaparId,
      uid: uid,
    );
    if (!vyaparIdUnique) {
      _setError('Vyapar ID is already used by another account.');
      return false;
    }

    _currentUser = AuthUser.fromMap(uid: uid, map: data);
    notifyListeners();
    return true;
  }

  Future<bool> _isFieldTaken(String field, String value) async {
    if (value.isEmpty) return false;
    final snapshot = await _firestoreClient
        .collection('users')
        .where(field, isEqualTo: value)
        .limit(1)
        .get();
    return snapshot.docs.isNotEmpty;
  }

  Future<bool> _isUniqueFieldForUser({
    required String field,
    required String value,
    required String uid,
  }) async {
    final snapshot = await _firestoreClient
        .collection('users')
        .where(field, isEqualTo: value)
        .limit(2)
        .get();

    if (snapshot.docs.isEmpty) return false;
    if (snapshot.docs.length == 1) {
      return snapshot.docs.first.id == uid;
    }
    return false;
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
