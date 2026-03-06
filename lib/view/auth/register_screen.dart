import 'package:flutter/material.dart';
import 'package:cherry_toast/cherry_toast.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:vyapar_book/config/app_routes.dart';
import 'package:vyapar_book/config/app_sizes.dart';
import 'package:vyapar_book/config/themes.dart';
import 'package:vyapar_book/view_model/auth_view_model.dart';
import 'package:vyapar_book/widgets/widgets.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _organizationController = TextEditingController();
  final _ownerNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _organizationController.dispose();
    _ownerNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _onRegisterPressed() async {
    if (!_formKey.currentState!.validate()) return;

    final authViewModel = context.read<AuthViewModel>();
    final phoneDigits = _phoneController.text.trim();
    final success = await authViewModel.register(
      organizationName: _organizationController.text,
      ownerName: _ownerNameController.text,
      email: _emailController.text,
      phone: '+91$phoneDigits',
      password: _passwordController.text,
    );

    if (!mounted) return;
    if (success) {
      context.go(AppRoutePaths.dashboard);
      return;
    }

    CherryToast.error(
      title: const Text('Registration Failed'),
      description: Text(
        authViewModel.errorMessage ?? 'Registration failed. Please try again.',
      ),
    ).show(context);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthViewModel>(
      builder: (context, authViewModel, child) {
        return Scaffold(
          appBar: AppBar(title: const Text('Register')),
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
                            'Create your Vyapar Book account',
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(color: AppColors.textPrimary),
                            textAlign: TextAlign.center,
                          ),
                          AppGaps.vLg,
                          AppTextField(
                          controller: _organizationController,
                          textInputAction: TextInputAction.next,
                          labelText: 'Company / Shop / Organization name',
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Organization name is required';
                            }
                            return null;
                          },
                        ),
                          AppGaps.vMd,
                          AppTextField(
                          controller: _ownerNameController,
                          textInputAction: TextInputAction.next,
                          labelText: 'Owner name',
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Owner name is required';
                            }
                            return null;
                          },
                        ),
                          AppGaps.vMd,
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
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          labelText: 'Phone',
                          hintText: '9876543210',
                          prefixText: '+91 ',
                          maxLength: 10,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                          validator: (value) {
                            final trimmed = value?.trim() ?? '';
                            if (trimmed.isEmpty || trimmed.length != 10) {
                              return 'Phone is required';
                            }
                            if (!RegExp(r'^[6-9][0-9]{9}$').hasMatch(trimmed)) {
                              return 'Enter a valid Indian mobile number';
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
                            if (value.length < 6) {
                              return 'Use at least 6 characters';
                            }
                            return null;
                          },
                        ),
                          AppGaps.vLg,
                          AppPrimaryButton(
                            label: 'Register',
                            isLoading: authViewModel.isLoading,
                            onPressed: _onRegisterPressed,
                          ),
                          AppGaps.vMd,
                          TextButton(
                            onPressed: () => context.go(AppRoutePaths.login),
                            child: const Text('Already have an account? Login'),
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
