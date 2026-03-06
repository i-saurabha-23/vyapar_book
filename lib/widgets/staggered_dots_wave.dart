import 'package:flutter/material.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:vyapar_book/config/themes.dart';

class StaggeredDotsWave extends StatelessWidget {
  const StaggeredDotsWave({
    super.key,
    this.size = 48,
    this.color,
  });

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return LoadingAnimationWidget.staggeredDotsWave(
      color: color ?? AppColors.primary,
      size: size,
    );
  }
}
