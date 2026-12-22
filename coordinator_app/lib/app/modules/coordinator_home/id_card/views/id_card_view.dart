import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_back_header.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_loading_view.dart';
import '../../../coordinator_dashboard/widgets/profile_avatar.dart';
import '../controllers/id_card_controller.dart';

class IdCardView extends GetView<IdCardController> {
  const IdCardView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final coordinator = controller.coordinator.value;
      if (coordinator == null) {
        return _loadingOrError(context);
      }

      return SafeArea(
        child: RefreshIndicator(
          onRefresh: controller.load,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppBackHeader(
                  'My Digital ID Card',
                  subtitle: 'PESI Coordinator',
                ),
                if (controller.isLoading.value) ...[
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(),
                ],
                const SizedBox(height: 16),
                RepaintBoundary(
                  key: controller.cardBoundaryKey,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.navy, AppColors.navyDark],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'PESI',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.white54),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Text(
                                    'COORDINATOR',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: .5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                ProfileAvatar(
                                  image: controller.profileImage.value,
                                  name: coordinator.name,
                                  size: 60,
                                  heroTag: 'coordinator-id-card-avatar',
                                  showCameraBadge: false,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        coordinator.name,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        coordinator.id,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                        ),
                                      ),
                                      Text(
                                        coordinator.homeBase,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const Divider(color: Colors.white24, height: 1),
                            const SizedBox(height: 12),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'REFERRAL CODE',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: .6,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        coordinator.referralCode,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: QrImageView(
                                    data: coordinator.id,
                                    size: 66,
                                    padding: EdgeInsets.zero,
                                    eyeStyle: const QrEyeStyle(
                                      eyeShape: QrEyeShape.square,
                                      color: AppColors.navy,
                                    ),
                                    dataModuleStyle: const QrDataModuleStyle(
                                      dataModuleShape: QrDataModuleShape.square,
                                      color: AppColors.navy,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Obx(
                  () => AppButton(
                    label: 'Download ID Card',
                    icon: Icons.download_outlined,
                    loading:
                        controller.activeExport.value ==
                        IdCardExportAction.download,
                    onPressed: controller.isExporting
                        ? null
                        : controller.download,
                  ),
                ),
                const SizedBox(height: 10),
                Obx(
                  () => AppButton(
                    key: controller.shareButtonKey,
                    label: 'Share ID Card',
                    icon: Icons.share_outlined,
                    outlined: true,
                    loading:
                        controller.activeExport.value ==
                        IdCardExportAction.share,
                    onPressed: controller.isExporting ? null : controller.share,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _loadingOrError(BuildContext context) {
    final isLoading = controller.isLoading.value;
    if (isLoading) {
      return const AppLoadingView(
        title: 'My Digital ID Card',
        subtitle: 'PESI Coordinator',
        message: 'Verifying your coordinator profile and preparing your ID.',
        icon: Icons.badge_outlined,
      );
    }
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.badge_outlined, size: 40),
              const SizedBox(height: 12),
              Text(
                controller.errorMessage.value.isEmpty
                    ? 'Could not load your ID card'
                    : controller.errorMessage.value,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              AppButton(label: 'Retry', onPressed: controller.load),
            ],
          ),
        ),
      ),
    );
  }
}
