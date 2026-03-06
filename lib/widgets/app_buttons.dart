import 'package:flutter/material.dart';
import 'package:vyapar_book/config/app_sizes.dart';
import 'package:vyapar_book/config/themes.dart';
import 'package:vyapar_book/widgets/staggered_dots_wave.dart';

class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.isLoading = false,
    this.height = AppSizes.buttonHeightLg,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        child: isLoading
            ? const SizedBox(
                width: AppSizes.iconXl,
                height: AppSizes.iconXl,
                child: StaggeredDotsWave(
                  size: AppSizes.iconXl,
                  color: AppColors.textOnPrimary,
                ),
              )
            : Text(label),
      ),
    );
  }
}

class AppCancelButton extends StatelessWidget {
  const AppCancelButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.height = AppSizes.buttonHeightLg,
  });

  final String label;
  final VoidCallback? onPressed;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        child: Text(label),
      ),
    );
  }
}

class AppDeleteButton extends StatelessWidget {
  const AppDeleteButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.height = AppSizes.buttonHeightLg,
  });

  final String label;
  final VoidCallback? onPressed;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.error,
          foregroundColor: AppColors.textOnPrimary,
        ),
        child: Text(label),
      ),
    );
  }
}
