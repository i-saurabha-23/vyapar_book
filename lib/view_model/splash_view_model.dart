import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:vyapar_book/config/app_routes.dart';
import 'package:vyapar_book/view_model/auth_view_model.dart';

class SplashViewModel extends ChangeNotifier {
  bool _isInitialized = false;

  bool get isInitialized => _isInitialized;

  Future<String> initialize({required AuthViewModel authViewModel}) async {
    await Future<void>.delayed(const Duration(seconds: 2));
    _isInitialized = true;
    notifyListeners();

    if (authViewModel.isLoggedIn) {
      return AppRoutePaths.dashboard;
    }

    return AppRoutePaths.login;
  }
}
