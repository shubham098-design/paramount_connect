import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../controllers/permission_controller.dart';

class PermissionCard extends StatelessWidget {
  const PermissionCard({
    super.key,
    required this.permission,
    required this.liveLocationSharingRequested,
    required this.liveLocationSharingActive,
    required this.canStartLiveLocationSharing,
    required this.isCoordinatorSignedIn,
    required this.status,
    required this.loading,
    required this.attempts,
    required this.onAllow,
    required this.onOpenSettings,
  });

  final PermType permission;
  final bool liveLocationSharingRequested;
  final bool liveLocationSharingActive;
  final bool canStartLiveLocationSharing;
  final bool isCoordinatorSignedIn;
  final PermStatus status;
  final bool loading;
  final int attempts;
  final VoidCallback onAllow;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final granted = status == PermStatus.granted;
    final borderColor = granted ? AppColors.green : AppColors.border;
    final background = granted
        ? AppColors.green.withValues(alpha: 0.06)
        : AppColors.white;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: granted
                      ? AppColors.green.withValues(alpha: 0.12)
                      : AppColors.blueNote,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  _icon,
                  color: granted ? AppColors.green : AppColors.navy,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: _trailing,
          ),
        ],
      ),
    );
  }

  Widget get _trailing {
    if (loading) {
      return const Align(
        key: ValueKey('loading'),
        alignment: Alignment.centerRight,
        child: Padding(
          padding: EdgeInsets.only(top: 8),
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.navy,
            ),
          ),
        ),
      );
    }
    if (status == PermStatus.granted) {
      if (permission == PermType.liveLocation) {
        return _liveLocationTrailing;
      }
      return Align(
        key: const ValueKey('granted'),
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle, color: AppColors.green, size: 19),
              const SizedBox(width: 6),
              Text(
                'Allowed',
                style: TextStyle(
                  color: AppColors.green,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final openSettings =
        status == PermStatus.permanentlyDenied || attempts >= 2;
    return Column(
      key: ValueKey(openSettings ? 'settings' : 'allow'),
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (status == PermStatus.denied && !openSettings)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Permission denied. Please allow to continue.',
                style: TextStyle(color: AppColors.red, fontSize: 12),
              ),
            ),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton.tonal(
              onPressed: openSettings ? onOpenSettings : onAllow,
              style: FilledButton.styleFrom(
                foregroundColor: openSettings ? AppColors.navy : AppColors.text,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                minimumSize: const Size(0, 40),
              ),
              child: Text(
                openSettings
                    ? 'Open settings'
                    : attempts > 0
                    ? 'Try again'
                    : 'Allow',
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget get _liveLocationTrailing {
    if (!canStartLiveLocationSharing) {
      return _sharingStatus('Available to coordinator accounts only');
    }
    if (liveLocationSharingActive) {
      return _sharingStatus('Sharing is on');
    }
    if (liveLocationSharingRequested && !isCoordinatorSignedIn) {
      return _sharingStatus('Will start after coordinator login');
    }

    return Column(
      key: const ValueKey('start-live-location-sharing'),
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Background access allowed',
              style: TextStyle(
                color: AppColors.green,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton.tonal(
              onPressed: onAllow,
              style: FilledButton.styleFrom(
                foregroundColor: AppColors.text,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                minimumSize: const Size(0, 40),
              ),
              child: Text(
                liveLocationSharingRequested ? 'Try again' : 'Start sharing',
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _sharingStatus(String message) => Align(
    key: ValueKey(message),
    alignment: Alignment.centerRight,
    child: Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle, color: AppColors.green, size: 19),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              message,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: AppColors.green,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  IconData get _icon => switch (permission) {
    PermType.contacts => Icons.contacts_outlined,
    PermType.location => Icons.location_on_outlined,
    PermType.liveLocation => Icons.my_location_outlined,
    PermType.photos => Icons.photo_outlined,
    PermType.videos => Icons.video_library_outlined,
    PermType.notifications => Icons.notifications_outlined,
    PermType.documents => Icons.folder_open_outlined,
  };

  String get _title => switch (permission) {
    PermType.contacts => 'Contacts',
    PermType.location => 'Location',
    PermType.liveLocation => 'Live location sharing',
    PermType.photos => 'Photos',
    PermType.videos => 'Videos',
    PermType.notifications => 'Notifications',
    PermType.documents => 'Documents (All Files Access)',
  };

  String get _description => switch (permission) {
    PermType.contacts => 'Required to complete coordinator registration',
    PermType.location => 'A location snapshot is saved during registration',
    PermType.liveLocation =>
      'Starts sharing now or at coordinator login. Turn it off anytime in Profile.',
    PermType.photos => 'Allows access to your photo library',
    PermType.videos => 'Allows access to videos in your library',
    PermType.notifications => 'Shows backup progress and important updates',
    PermType.documents => 'Allows eligible documents to be backed up',
  };
}
