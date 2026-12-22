import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';

class InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;
  final bool isLast;
  final bool showStatusChip;

  const InfoRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
    this.isLast = false,
    this.showStatusChip = false,
  });

  bool get _isMissing {
    final normalized = value.trim().toLowerCase();
    return normalized.isEmpty ||
        normalized == '-' ||
        normalized == 'not provided' ||
        normalized == 'not available';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final iconBackground = Theme.of(context).brightness == Brightness.dark
        ? colors.primaryContainer
        : AppColors.profileIconBackground;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? colors.primary
                      : AppColors.profileIconForeground,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: GoogleFonts.inter(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 3),
                    if (showStatusChip)
                      _StatusChip(value: value)
                    else
                      Text(
                        _isMissing ? 'Not provided' : value,
                        style: GoogleFonts.inter(
                          color: _isMissing
                              ? AppColors.muted
                              : colors.onSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          fontStyle: _isMissing ? FontStyle.italic : null,
                        ),
                      ),
                  ],
                ),
              ),
              trailing ?? const SizedBox.shrink(),
            ],
          ),
        ),
        if (!isLast) Divider(height: 1, color: colors.outlineVariant),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String value;

  const _StatusChip({required this.value});

  @override
  Widget build(BuildContext context) {
    final active = value.toLowerCase() == 'active';
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: active
            ? isDark
                  ? colors.tertiaryContainer
                  : AppColors.profileStatusBackground
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        value.isEmpty ? 'Active' : value,
        style: GoogleFonts.inter(
          color: active
              ? isDark
                    ? colors.onTertiaryContainer
                    : AppColors.profileStatusForeground
              : colors.onSurfaceVariant,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
