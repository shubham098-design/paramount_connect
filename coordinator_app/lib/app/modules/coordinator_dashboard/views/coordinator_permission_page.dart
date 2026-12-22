import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_colors.dart';
import '../controllers/permission_controller.dart';
import 'permission_card.dart';

class CoordinatorPermissionPage extends GetView<PermissionController> {
  const CoordinatorPermissionPage({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final sheetHeight = (size.height * .5).clamp(340.0, 520.0).toDouble();
    final permissions = controller.applicablePermissions;

    return Obx(
      () => PopScope(
        canPop: controller.canDismissPermissionSheet.value,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          child: Container(
            height: sheetHeight,
            decoration: BoxDecoration(
              color: AppColors.scaffold,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(26),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.profileIconBackground,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.verified_user_outlined,
                            color: AppColors.navy,
                            size: 23,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Permissions needed',
                                style: TextStyle(
                                  color: AppColors.text,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Contacts, Location and Live location are required.',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${controller.grantedCount}/${controller.permissionCount}',
                            style: const TextStyle(
                              color: AppColors.navy,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      itemCount: permissions.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final permission = permissions[index];
                        return Obx(
                          () => PermissionCard(
                            permission: permission,
                            liveLocationSharingRequested:
                                permission == PermType.liveLocation &&
                                controller.liveLocationSharingRequested.value,
                            liveLocationSharingActive:
                                permission == PermType.liveLocation &&
                                controller.isLiveLocationSharingActive,
                            canStartLiveLocationSharing:
                                controller.canStartLiveLocationSharing,
                            isCoordinatorSignedIn:
                                controller.isCoordinatorSignedIn,
                            status:
                                controller.statuses[permission] ??
                                PermStatus.unknown,
                            loading: controller.loading.contains(permission),
                            attempts: controller.attemptsFor(permission),
                            onAllow: () =>
                                controller.requestPermission(permission),
                            onOpenSettings: controller.openSettings,
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: controller.allGranted
                            ? controller.continueAfterPermissions
                            : null,
                        child: const Text('Continue'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
