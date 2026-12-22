import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class InfoNote extends StatelessWidget {
  final String text;
  final String type;
  const InfoNote(this.text, {super.key, this.type = 'blue'});

  @override
  Widget build(BuildContext context) {
    final color = type == 'amber'
        ? AppColors.amberNote
        : type == 'yellow'
            ? AppColors.yellowNote
            : AppColors.blueNote;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
