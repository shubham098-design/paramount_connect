import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/client_model.dart';

class ClientDirectoryCard extends StatelessWidget {
  final ClientModel client;
  final VoidCallback onTap;

  const ClientDirectoryCard({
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
    final callDue = client.callDueAt == null
        ? 'Call ${client.callStatus ?? 'Pending'}'
        : 'Call due ${MaterialLocalizations.of(context).formatMediumDate(client.callDueAt!)}';
    final statusColor = _statusColor(client.status);

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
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
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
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
                    if (location.isNotEmpty)
                      Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.muted,
                          fontSize: 10,
                        ),
                      ),
                    Text(
                      callDue,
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
              Container(
                constraints: const BoxConstraints(maxWidth: 80),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: .13),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  client.status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color _statusColor(String status) {
  switch (status.toLowerCase()) {
    case 'approved':
    case 'active':
    case 'verified':
      return AppColors.green;
    case 'rejected':
    case 'cancelled':
      return AppColors.red;
    default:
      return AppColors.amber;
  }
}
