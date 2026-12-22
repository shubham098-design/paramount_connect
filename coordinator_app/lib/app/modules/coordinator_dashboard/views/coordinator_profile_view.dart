import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/logout_confirmation_dialog.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/coordinator_model.dart';
import '../controllers/coordinator_dashboard_controller.dart';
import '../widgets/info_row.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/session_expired_notice.dart';
import '../widgets/state_chips.dart';
import '../widgets/coordinator_loading_skeleton.dart';
import '../../../routes/app_routes.dart';

class CoordinatorProfileView extends GetView<CoordinatorDashboardController> {
  const CoordinatorProfileView({super.key});

  @override
  Widget build(BuildContext context) {
    final inheritedTheme = Theme.of(context);
    final colors = inheritedTheme.colorScheme;

    return Theme(
      data: inheritedTheme.copyWith(
        textTheme: GoogleFonts.interTextTheme(inheritedTheme.textTheme),
        primaryTextTheme: GoogleFonts.interTextTheme(
          inheritedTheme.primaryTextTheme,
        ),
      ),
      child: Container(
        color: AppColors.profileBackground,
        child: RefreshIndicator(
          onRefresh: controller.loadCoordinatorProfile,
          child: Obx(() {
            final coordinator = controller.coordinatorProfile.value;
            if (coordinator == null) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
                children: [
                  if (controller.isLoadingCoordinatorProfile.value)
                    const CoordinatorProfileLoadingSkeleton()
                  else if (controller.isSessionExpired.value)
                    SessionExpiredNotice(onSignInAgain: controller.signInAgain)
                  else
                    Column(
                      children: [
                        Text(
                          controller
                                  .coordinatorProfileErrorMessage
                                  .value
                                  .isEmpty
                              ? 'Could not load your profile'
                              : controller.coordinatorProfileErrorMessage.value,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            color: colors.onSurface,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 12),
                        AppButton(
                          label: 'Retry',
                          onPressed: controller.loadCoordinatorProfile,
                        ),
                      ],
                    ),
                ],
              );
            }

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
              children: [
                if (controller.isSessionExpired.value) ...[
                  SessionExpiredNotice(onSignInAgain: controller.signInAgain),
                  const SizedBox(height: 14),
                ],
                Row(
                  children: [
                    ProfileAvatar(
                      image: controller.profileImage.value,
                      name: coordinator.name,
                      size: 46,
                      heroTag: 'coordinator-profile-avatar',
                      showCameraBadge: false,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            coordinator.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              _ProfilePill(
                                text: coordinator.id,
                                background: AppColors.profileIconBackground,
                                foreground: AppColors.navy,
                              ),
                              const SizedBox(width: 5),
                              StatusChip(coordinator.status),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Edit profile',
                      onPressed: () => Get.toNamed(
                        AppRoutes.coordinatorProfileEdit,
                        arguments: coordinator,
                      ),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(36, 36),
                        padding: const EdgeInsets.all(8),
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _ReferralCodeCard(
                  code: coordinator.referralCode,
                  onCopy: _isMissing(coordinator.referralCode)
                      ? null
                      : () async {
                          await Clipboard.setData(
                            ClipboardData(text: coordinator.referralCode),
                          );
                          Get.snackbar('Copied', 'Referral code copied');
                        },
                ),
                const SizedBox(height: 10),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      _ProfileCategory(
                        title: 'Personal information',
                        subtitle: 'Mobile, email, blood group',
                        icon: Icons.person_outline,
                        child: _personalInformation(coordinator),
                      ),
                      Divider(height: 1, color: AppColors.border),
                      _ProfileCategory(
                        title: 'Registration details',
                        subtitle: 'Father name, DOB, emergency contact',
                        icon: Icons.badge_outlined,
                        child: _registrationDetails(coordinator),
                      ),
                      Divider(height: 1, color: AppColors.border),
                      _ProfileCategory(
                        title: 'Addresses',
                        subtitle: 'Permanent and communication',
                        icon: Icons.place_outlined,
                        child: _addresses(coordinator),
                      ),
                      Divider(height: 1, color: AppColors.border),
                      _ProfileCategory(
                        title: 'Operating states',
                        subtitle: coordinator.approvedStates.isEmpty
                            ? 'No states available'
                            : coordinator.approvedStates.join(', '),
                        icon: Icons.map_outlined,
                        child: _operatingStates(coordinator),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // Temporarily hidden; Settings container is not available in this build.
                // _settings(colors),
                // const SizedBox(height: 8),
                Center(
                  child: TextButton.icon(
                    onPressed: _confirmLogout,
                    icon: Icon(Icons.logout_rounded, color: colors.error),
                    label: Text(
                      'Log out',
                      style: TextStyle(
                        color: colors.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _personalInformation(CoordinatorModel coordinator) {
    return Column(
      children: [
        InfoRow(
          icon: Icons.phone_outlined,
          label: 'Mobile',
          value: coordinator.mobile,
        ),
        InfoRow(
          icon: Icons.email_outlined,
          label: 'Email',
          value: coordinator.email,
        ),
        InfoRow(
          icon: Icons.bloodtype_outlined,
          label: 'Blood group',
          value: coordinator.bloodGroup,
        ),
        InfoRow(
          icon: Icons.location_city_outlined,
          label: 'City',
          value: coordinator.city,
          isLast: true,
        ),
      ],
    );
  }

  Widget _registrationDetails(CoordinatorModel coordinator) {
    return Column(
      children: [
        InfoRow(
          icon: Icons.person_outline,
          label: 'Father name',
          value: coordinator.fatherName,
        ),
        InfoRow(
          icon: Icons.cake_outlined,
          label: 'Date of birth',
          value: _formatDateOfBirth(coordinator.dateOfBirth),
        ),
        InfoRow(
          icon: Icons.wc_outlined,
          label: 'Gender',
          value: coordinator.gender,
        ),
        InfoRow(
          icon: Icons.family_restroom_outlined,
          label: 'Marital status',
          value: coordinator.maritalStatus,
        ),
        InfoRow(
          icon: Icons.contact_phone_outlined,
          label: 'Emergency contact',
          value: coordinator.emergencyContactNumber,
          isLast: true,
        ),
      ],
    );
  }

  Widget _addresses(CoordinatorModel coordinator) {
    return Column(
      children: [
        InfoRow(
          icon: Icons.home_work_outlined,
          label: 'Permanent address',
          value: coordinator.permanentAddress,
        ),
        InfoRow(
          icon: Icons.markunread_mailbox_outlined,
          label: 'Communication address',
          value: coordinator.communicationAddress,
          isLast: true,
        ),
      ],
    );
  }

  Widget _operatingStates(CoordinatorModel coordinator) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: StateChips(states: coordinator.approvedStates),
    );
  }

  Future<void> _confirmLogout() async {
    await Get.dialog<void>(
      LogoutConfirmationDialog(
        message:
            'You will need to sign in again to access your coordinator account.',
        isLoggingOut: controller.isLoggingOut,
        onLogout: controller.logout,
      ),
      barrierDismissible: false,
    );
  }

  String _formatDateOfBirth(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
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
    return '${date.day.toString().padLeft(2, '0')} '
        '${months[date.month - 1]} ${date.year}';
  }

  bool _isMissing(String value) {
    final normalized = value.trim().toLowerCase();
    return normalized.isEmpty ||
        normalized == '-' ||
        normalized == 'not provided' ||
        normalized == 'not available';
  }
}

class _ProfilePill extends StatelessWidget {
  final String text;
  final Color background;
  final Color foreground;

  const _ProfilePill({
    required this.text,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: foreground,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _ReferralCodeCard extends StatelessWidget {
  final String code;
  final VoidCallback? onCopy;

  const _ReferralCodeCard({required this.code, required this.onCopy});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'REFERRAL CODE',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .7,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  code.isEmpty ? 'Not available' : code,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy referral code',
            onPressed: onCopy,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            padding: const EdgeInsets.all(6),
            style: IconButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: .12),
            ),
            icon: const Icon(Icons.copy_rounded, size: 15),
          ),
        ],
      ),
    );
  }
}

class _ProfileCategory extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;

  const _ProfileCategory({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        minTileHeight: 62,
        leading: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: AppColors.profileIconBackground,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: AppColors.navy),
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: AppColors.muted, fontSize: 11),
        ),
        children: [child],
      ),
    );
  }
}
