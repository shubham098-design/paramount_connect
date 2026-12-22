import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'app_card.dart';
import 'status_chip.dart';

class ClientListTile extends StatelessWidget {
  final String name;
  final String city;
  final String status;
  final int target;
  final VoidCallback onTap;

  const ClientListTile({
    super.key,
    required this.name,
    required this.city,
    required this.status,
    required this.target,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.navy.withValues(alpha: .1),
            foregroundColor: AppColors.navy,
            child: Text(name.substring(0, 1)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                const SizedBox(height: 3),
                Text(
                  '$city · Target $target',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          StatusChip(status),
        ],
      ),
    );
  }
}
