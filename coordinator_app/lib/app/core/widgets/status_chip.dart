import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class StatusChip extends StatelessWidget {
  final String label;
  const StatusChip(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    Color color;
    switch (label.toLowerCase()) {
      case 'approved':
      case 'verified':
      case 'uploaded':
      case 'active':
      case 'normal':
      case 'signed':
      case 'done':
      case 'available':
        color = AppColors.green;
        break;
      case 'chemical':
      case 'pending':
      case 'pending approval':
      case 'under review':
        color = AppColors.amber;
        break;
      case 'scheduled':
        color = Theme.of(context).colorScheme.primary;
        break;
      default:
        color = AppColors.red;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
