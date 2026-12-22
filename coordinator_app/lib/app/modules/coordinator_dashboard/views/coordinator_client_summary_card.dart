import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/client_model.dart';

class CoordinatorClientSummaryCard extends StatelessWidget {
  final ClientModel client;
  final VoidCallback onTap;

  const CoordinatorClientSummaryCard({
    super.key,
    required this.client,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final location = [
      client.city,
      client.proposalCity,
      client.proposalLocation,
    ].where((value) => value.trim().isNotEmpty).toSet().join(' · ');
    return Material(
      color: theme.colorScheme.surface,
      elevation: 0,
      shadowColor: Colors.black.withValues(alpha: .05),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.profileIconBackground,
                    foregroundColor: AppColors.navy,
                    child: Text(
                      client.name.trim().isEmpty
                          ? '?'
                          : client.name.trim()[0].toUpperCase(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Positioned(
                    right: -1,
                    bottom: 0,
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: AppColors.green,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: theme.colorScheme.surface,
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      client.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      [
                        location,
                        _followUpLabel(client),
                      ].where((value) => value.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.muted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _ClientStatusPill(status: client.status),
            ],
          ),
        ),
      ),
    );
  }
}

String _followUpLabel(ClientModel client) {
  final dueAt = client.callDueAt;
  if (dueAt == null) return 'Call ${client.callStatus ?? 'Pending'}';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return 'Call due ${dueAt.day} ${months[dueAt.month - 1]}';
}

class _ClientStatusPill extends StatelessWidget {
  final String status;

  const _ClientStatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final normalizedStatus = status.toLowerCase();
    final color = switch (normalizedStatus) {
      'approved' || 'verified' || 'active' => AppColors.green,
      'rejected' || 'cancelled' => AppColors.red,
      _ => AppColors.amber,
    };
    return Container(
      constraints: const BoxConstraints(maxWidth: 78),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
