import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_typography.dart';

/// Komponen tombol sekunder sesuai standar Stitch Design System
/// Height: 52dp, surface #FFFFFF, outline 1.5px #0F9D94, text #0F9D94
class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double? width;

  const SecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null;
    final contentColor = isEnabled ? AppColors.primary : AppColors.outline;
    final borderColor = isEnabled ? AppColors.primary : AppColors.outlineVariant;

    return SizedBox(
      width: width ?? double.infinity,
      height: 52,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: contentColor,
          disabledForegroundColor: AppColors.outline,
          backgroundColor: isEnabled ? AppColors.surface : AppColors.surfaceContainerLow,
          disabledBackgroundColor: AppColors.surfaceContainerLow,
          side: BorderSide(color: borderColor, width: isEnabled ? 1.5 : 1.0),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: contentColor),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: AppTypography.labelLg.copyWith(
                    color: contentColor,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

