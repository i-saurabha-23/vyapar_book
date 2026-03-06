import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:cherry_toast/cherry_toast.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import 'package:vyapar_book/config/app_routes.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:vyapar_book/config/firebase_constants.dart';
import 'package:vyapar_book/config/themes.dart';
import 'package:vyapar_book/view_model/auth_view_model.dart';
import 'package:vyapar_book/view_model/splash_view_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _registerFilePicker();
  String? firebaseInitError;

  try {
    await Firebase.initializeApp(options: FirebaseConstants.options);
    debugPrint('Firebase initialized successfully.');
  } catch (error) {
    firebaseInitError = error.toString();
    debugPrint('Firebase initialization failed: $firebaseInitError');
  }

  runApp(MyApp(firebaseInitError: firebaseInitError));

  if (firebaseInitError != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = AppRoutes.rootNavigatorKey.currentContext;
      if (context == null) return;

      CherryToast.error(
        title: const Text('Firebase Error'),
        description: Text(firebaseInitError!),
      ).show(context);
    });
  }
}

void _registerFilePicker() {
  try {
    if (kIsWeb) return;

    switch (defaultTargetPlatform) {
      case TargetPlatform.windows:
        FilePicker.platform = FilePickerWindows();
        return;
      case TargetPlatform.linux:
        FilePicker.platform = FilePickerLinux();
        return;
      case TargetPlatform.macOS:
        FilePicker.platform = FilePickerMacOS();
        return;
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.fuchsia:
        FilePicker.platform = FilePickerIO();
        return;
    }
  } catch (error) {
    debugPrint('FilePicker registration failed: $error');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({required this.firebaseInitError, super.key});

  final String? firebaseInitError;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthViewModel>(create: (_) => AuthViewModel()),
        ChangeNotifierProvider<SplashViewModel>(
          create: (_) => SplashViewModel(),
        ),
      ],
      child: MaterialApp.router(
        title: 'Vyapar Book',
        theme: AppTheme.lightTheme,
        routerConfig: AppRoutes.router,
      ),
    );
  }
}
