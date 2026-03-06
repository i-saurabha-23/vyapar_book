import 'package:flutter/material.dart';
import 'package:cherry_toast/cherry_toast.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:vyapar_book/config/app_routes.dart';
import 'package:vyapar_book/config/app_sizes.dart';
import 'package:vyapar_book/config/themes.dart';
import 'package:vyapar_book/view_model/auth_view_model.dart';
import 'package:vyapar_book/widgets/widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _onLoginPressed() async {
    if (!_formKey.currentState!.validate()) return;

    final authViewModel = context.read<AuthViewModel>();
    final success = await authViewModel.login(
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (!mounted) return;
    if (success) {
      context.go(AppRoutePaths.dashboard);
      return;
    }

    CherryToast.error(
      title: const Text('Login Failed'),
      description: Text(
        authViewModel.errorMessage ?? 'Login failed. Please try again.',
      ),
    ).show(context);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthViewModel>(
      builder: (context, authViewModel, child) {
        return Scaffold(
          appBar: AppBar(title: const Text('Login')),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppSizes.maxDialogWidth),
                child: SingleChildScrollView(
                  padding: AppInsets.screen,
                  child: AppCard(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Vyapar Book',
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(color: AppColors.textPrimary),
                            textAlign: TextAlign.center,
                          ),
                          AppGaps.vLg,
                          AppTextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          labelText: 'Email',
                          hintText: 'you@company.com',
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Email is required';
                            }
                            return null;
                          },
                        ),
                          AppGaps.vMd,
                          AppTextField(
                          controller: _passwordController,
                          obscureText: authViewModel.isPasswordHidden,
                          textInputAction: TextInputAction.done,
                          labelText: 'Password',
                          suffixIcon: IconButton(
                            onPressed: authViewModel.togglePasswordVisibility,
                            icon: Icon(
                              authViewModel.isPasswordHidden
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Password is required';
                            }
                            return null;
                          },
                        ),
                          AppGaps.vLg,
                          AppPrimaryButton(
                            label: 'Login',
                            isLoading: authViewModel.isLoading,
                            onPressed: _onLoginPressed,
                          ),
                          AppGaps.vMd,
                          TextButton(
                            onPressed: () => context.go(AppRoutePaths.register),
                            child: const Text('Create a new account'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
