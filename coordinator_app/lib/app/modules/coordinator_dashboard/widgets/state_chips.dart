import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';

class StateChips extends StatelessWidget {
  final List<String> states;

  const StateChips({super.key, required this.states});

  @override
  Widget build(BuildContext context) {
    if (states.isEmpty) {
      return Text(
        'No operating states available',
        style: GoogleFonts.inter(
          color: AppColors.muted,
          fontSize: 13,
          fontStyle: FontStyle.italic,
        ),
      );
    }

    final colors = Theme.of(context).colorScheme;
    final background = Theme.of(context).brightness == Brightness.dark
        ? colors.primaryContainer
        : AppColors.profileIconBackground;
    final foreground = Theme.of(context).brightness == Brightness.dark
        ? colors.onPrimaryContainer
        : AppColors.profileIconForeground;

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: states
          .map(
            (state) => Chip(
              label: Text(state),
              backgroundColor: background,
              side: BorderSide.none,
              shape: const StadiumBorder(),
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              labelStyle: GoogleFonts.inter(
                color: foreground,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
          .toList(),
    );
  }
}
