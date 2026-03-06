import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:vyapar_book/config/themes.dart';
import 'package:vyapar_book/view_model/auth_view_model.dart';
import 'package:vyapar_book/view_model/splash_view_model.dart';
import 'package:vyapar_book/widgets/widgets.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final splashViewModel = context.read<SplashViewModel>();
      final authViewModel = context.read<AuthViewModel>();
      final nextRoute = await splashViewModel.initialize(
        authViewModel: authViewModel,
      );
      if (!mounted) return;
      context.go(nextRoute);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.primary.withValues(alpha: 0.95),
              AppColors.primaryDark,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.book_rounded, size: 84, color: Colors.white),
              SizedBox(height: 20),
              Text(
                'Vyapar Book',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: 0.4,
                ),
              ),
              SizedBox(height: 16),
              StaggeredDotsWave(
                color: Colors.white,
                size: 56,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
