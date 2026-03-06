import 'package:flutter/widgets.dart';

/// App-wide size tokens to keep spacing and dimensions consistent.
abstract final class AppSizes {
  // Base spacing scale (use these for gaps, paddings and margins).
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 40;
  static const double giant = 48;

  // Common radii.
  static const double radiusSm = 6;
  static const double radiusMd = 10;
  static const double radiusLg = 14;
  static const double radiusXl = 20;
  static const double radiusPill = 999;

  // Common border widths.
  static const double borderThin = 1;
  static const double borderMedium = 2;

  // Common sizes.
  static const double iconSm = 16;
  static const double iconMd = 20;
  static const double iconLg = 24;
  static const double iconXl = 32;

  static const double buttonHeightSm = 36;
  static const double buttonHeightMd = 44;
  static const double buttonHeightLg = 52;

  static const double inputHeight = 48;
  static const double appBarHeight = 56;
  static const double listItemMinHeight = 48;
  static const double bottomSheetHandleWidth = 36;
  static const double bottomSheetHandleHeight = 4;

  // Layout constraints.
  static const double maxContentWidth = 640;
  static const double maxDialogWidth = 420;
  static const double minTapTarget = 48;
  static const double cardElevation = 2;
}

/// Reusable paddings and margins. Prefer these over random EdgeInsets values.
abstract final class AppInsets {
  static const EdgeInsets none = EdgeInsets.zero;

  // Symmetric defaults.
  static const EdgeInsets allXs = EdgeInsets.all(AppSizes.xs);
  static const EdgeInsets allSm = EdgeInsets.all(AppSizes.sm);
  static const EdgeInsets allMd = EdgeInsets.all(AppSizes.md);
  static const EdgeInsets allLg = EdgeInsets.all(AppSizes.lg);
  static const EdgeInsets allXl = EdgeInsets.all(AppSizes.xl);

  // Screen and section paddings.
  static const EdgeInsets screen = EdgeInsets.symmetric(
    horizontal: AppSizes.lg,
    vertical: AppSizes.lg,
  );
  static const EdgeInsets section = EdgeInsets.symmetric(vertical: AppSizes.xl);

  // Directional shortcuts.
  static const EdgeInsets hSm = EdgeInsets.symmetric(horizontal: AppSizes.sm);
  static const EdgeInsets hMd = EdgeInsets.symmetric(horizontal: AppSizes.md);
  static const EdgeInsets hLg = EdgeInsets.symmetric(horizontal: AppSizes.lg);
  static const EdgeInsets hXl = EdgeInsets.symmetric(horizontal: AppSizes.xl);

  static const EdgeInsets vSm = EdgeInsets.symmetric(vertical: AppSizes.sm);
  static const EdgeInsets vMd = EdgeInsets.symmetric(vertical: AppSizes.md);
  static const EdgeInsets vLg = EdgeInsets.symmetric(vertical: AppSizes.lg);
  static const EdgeInsets vXl = EdgeInsets.symmetric(vertical: AppSizes.xl);

  // Component-level defaults.
  static const EdgeInsets card = EdgeInsets.all(AppSizes.lg);
  static const EdgeInsets dialog = EdgeInsets.all(AppSizes.xl);
  static const EdgeInsets chip = EdgeInsets.symmetric(
    horizontal: AppSizes.md,
    vertical: AppSizes.xs,
  );
  static const EdgeInsets button = EdgeInsets.symmetric(
    horizontal: AppSizes.lg,
    vertical: AppSizes.md,
  );
  static const EdgeInsets input = EdgeInsets.symmetric(
    horizontal: AppSizes.md,
    vertical: AppSizes.sm,
  );
}

/// Prebuilt spacing widgets to avoid repeated SizedBox literals.
abstract final class AppGaps {
  static const Widget xxs = SizedBox(width: AppSizes.xxs, height: AppSizes.xxs);
  static const Widget xs = SizedBox(width: AppSizes.xs, height: AppSizes.xs);
  static const Widget sm = SizedBox(width: AppSizes.sm, height: AppSizes.sm);
  static const Widget md = SizedBox(width: AppSizes.md, height: AppSizes.md);
  static const Widget lg = SizedBox(width: AppSizes.lg, height: AppSizes.lg);
  static const Widget xl = SizedBox(width: AppSizes.xl, height: AppSizes.xl);
  static const Widget xxl = SizedBox(width: AppSizes.xxl, height: AppSizes.xxl);
  static const Widget xxxl =
      SizedBox(width: AppSizes.xxxl, height: AppSizes.xxxl);

  static const Widget hXs = SizedBox(width: AppSizes.xs);
  static const Widget hSm = SizedBox(width: AppSizes.sm);
  static const Widget hMd = SizedBox(width: AppSizes.md);
  static const Widget hLg = SizedBox(width: AppSizes.lg);
  static const Widget hXl = SizedBox(width: AppSizes.xl);

  static const Widget vXs = SizedBox(height: AppSizes.xs);
  static const Widget vSm = SizedBox(height: AppSizes.sm);
  static const Widget vMd = SizedBox(height: AppSizes.md);
  static const Widget vLg = SizedBox(height: AppSizes.lg);
  static const Widget vXl = SizedBox(height: AppSizes.xl);
  static const Widget vXxl = SizedBox(height: AppSizes.xxl);
}
