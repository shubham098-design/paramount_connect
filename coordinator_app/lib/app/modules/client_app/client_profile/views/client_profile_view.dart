import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/logout_confirmation_dialog.dart';
import '../../../coordinator_dashboard/widgets/coordinator_loading_skeleton.dart';
import '../../../../routes/app_routes.dart';
import '../controllers/client_profile_controller.dart';

class ClientProfileView extends GetView<ClientProfileController> {
  const ClientProfileView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.profileBackground,
      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: AppColors.profileBackground,
        elevation: 0,
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const _ClientProfileLoadingSkeleton();
        }
        return RefreshIndicator(
          onRefresh: controller.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
            children: [
              AppCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    SizedBox(
                      width: 64,
                      height: 64,
                      child: ClipOval(
                        child: controller.photoBytes.value == null
                            ? ColoredBox(
                                color: AppColors.navy,
                                child: Center(
                                  child: Text(
                                    controller.name.text.isEmpty
                                        ? 'C'
                                        : controller.name.text[0].toUpperCase(),
                                    style: GoogleFonts.inter(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              )
                            : Image.memory(
                                controller.photoBytes.value!,
                                fit: BoxFit.cover,
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            controller.name.text,
                            style: GoogleFonts.inter(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            controller.city.text,
                            style: GoogleFonts.inter(
                              color: AppColors.muted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Edit profile',
                      onPressed: () => Get.toNamed(AppRoutes.clientProfileEdit),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  children: [
                    _ProfileInfoRow(
                      icon: Icons.location_city_outlined,
                      label: 'City',
                      value: controller.city.text,
                    ),
                    _ProfileInfoRow(
                      icon: Icons.map_outlined,
                      label: 'Proposal city',
                      value: controller.proposalCity.text,
                    ),
                    _ProfileInfoRow(
                      icon: Icons.place_outlined,
                      label: 'Proposal location',
                      value: controller.proposalLocation.text,
                    ),
                    _ProfileInfoRow(
                      icon: Icons.business_center_outlined,
                      label: 'Proposal type',
                      value: controller.proposalType.text,
                    ),
                    _ProfileInfoRow(
                      icon: Icons.phone_outlined,
                      label: 'Mobile',
                      value: controller.mobile.value,
                    ),
                    _ProfileInfoRow(
                      icon: Icons.email_outlined,
                      label: 'Email',
                      value: controller.email.value,
                      isLast: true,
                    ),
                  ],
                ),
              ),
              // Temporarily hidden: live location sharing remains enabled in the background.
              // AppCard(
              //   padding: EdgeInsets.zero,
              //   child: SwitchListTile(
              //     title: const Text(
              //       'Share live location',
              //       style: TextStyle(fontWeight: FontWeight.w700),
              //     ),
              //     subtitle: Text('Live location sharing is on'),
              //     value: true,
              //     onChanged: null,
              //   ),
              // ),
              const SizedBox(height: 12),
              AppButton(
                label: 'Logout',
                outlined: true,
                onPressed: _confirmLogout,
              ),
            ],
          ),
        );
      }),
    );
  }

  Future<void> _confirmLogout() async {
    await Get.dialog<void>(
      LogoutConfirmationDialog(
        message:
            'You will need to sign in again to access your client account.',
        isLoggingOut: controller.isLoggingOut,
        onLogout: controller.signOut,
      ),
      barrierDismissible: false,
    );
  }
}

class _ProfileInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isLast;

  const _ProfileInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: AppColors.navy),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value.isEmpty ? 'Not provided' : value,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!isLast) const Divider(height: 1),
      ],
    );
  }
}

class _ClientProfileLoadingSkeleton extends StatelessWidget {
  const _ClientProfileLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return CoordinatorShimmer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth - 28;
          return ListView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
            children: [
              CoordinatorSkeletonBlock(width: width, height: 92, radius: 16),
              const SizedBox(height: 12),
              CoordinatorSkeletonBlock(width: width, height: 330, radius: 16),
              const SizedBox(height: 12),
              CoordinatorSkeletonBlock(width: width, height: 72, radius: 16),
              const SizedBox(height: 12),
              CoordinatorSkeletonBlock(width: width, height: 52, radius: 14),
            ],
          );
        },
      ),
    );
  }
}
