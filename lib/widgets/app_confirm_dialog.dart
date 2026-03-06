import 'package:flutter/material.dart';
import 'package:vyapar_book/config/app_sizes.dart';
import 'package:vyapar_book/config/themes.dart';
import 'package:vyapar_book/widgets/app_buttons.dart';

Future<bool> showAppConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  String confirmText = 'Confirm',
  String cancelText = 'Cancel',
  bool isDestructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        ),
        titlePadding: const EdgeInsets.fromLTRB(
          AppSizes.xl,
          AppSizes.xl,
          AppSizes.xl,
          AppSizes.sm,
        ),
        contentPadding: const EdgeInsets.fromLTRB(
          AppSizes.xl,
          0,
          AppSizes.xl,
          AppSizes.lg,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(
          AppSizes.lg,
          0,
          AppSizes.lg,
          AppSizes.lg,
        ),
        backgroundColor: AppColors.surface,
        title: Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(color: AppColors.textPrimary),
        ),
        content: Text(
          message,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: AppCancelButton(
                  label: cancelText,
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                ),
              ),
              AppGaps.hSm,
              Expanded(
                child: isDestructive
                    ? AppDeleteButton(
                        label: confirmText,
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                      )
                    : AppPrimaryButton(
                        label: confirmText,
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                      ),
              ),
            ],
          ),
        ],
      );
    },
  );

  return result ?? false;
}
