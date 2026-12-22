import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../routes/app_routes.dart';
import 'coordinator_client_summary_card.dart';
import 'coordinator_profile_view.dart';
import '../controllers/coordinator_controller.dart';
import '../controllers/coordinator_dashboard_controller.dart';
import '../../coordinator_clients/controllers/coordinator_clients_controller.dart';
import '../../coordinator_clients/views/coordinator_clients_view.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/coordinator_loading_skeleton.dart';
import '../widgets/session_expired_notice.dart';

class CoordinatorDashboardView extends GetView<CoordinatorDashboardController> {
  const CoordinatorDashboardView({super.key});

  @override
  Widget build(BuildContext context) {
    final shared = Get.find<CoordinatorController>();
    return Obx(() {
      final selectedTab = controller.selectedTab.value;
      final isInitialHomeLoading =
          controller.coordinatorProfile.value == null &&
          controller.isLoadingCoordinatorProfile.value &&
          shared.clients.isEmpty &&
          shared.isLoadingClients.value;
      return PopScope(
        canPop: selectedTab == 0,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) controller.handleSystemBack();
        },
        child: Scaffold(
          body: SafeArea(
            child: IndexedStack(
              index: selectedTab,
              children: [
                if (isInitialHomeLoading)
                  const CoordinatorDashboardLoadingSkeleton()
                else
                  RefreshIndicator(
                    onRefresh: () => _refreshHome(shared),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Obx(() {
                                final profile =
                                    controller.coordinatorProfile.value;
                                final name =
                                    profile?.name ??
                                    (controller
                                            .isLoadingCoordinatorProfile
                                            .value
                                        ? 'Loading profile...'
                                        : 'Profile unavailable');
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'PESI Coordinator',
                                      style: TextStyle(
                                        color: AppColors.muted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Hi, $name',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 21,
                                      ),
                                    ),
                                    if (profile == null &&
                                        !controller
                                            .isLoadingCoordinatorProfile
                                            .value &&
                                        controller
                                            .coordinatorProfileErrorMessage
                                            .value
                                            .isNotEmpty)
                                      InkWell(
                                        onTap:
                                            controller.loadCoordinatorProfile,
                                        child: Text(
                                          '${controller.coordinatorProfileErrorMessage.value}  Retry',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: AppColors.muted,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              }),
                            ),
                            Obx(() {
                              final profile =
                                  controller.coordinatorProfile.value;
                              return ProfileAvatar(
                                image: controller.profileImage.value,
                                name: profile?.name ?? 'C',
                                size: 34,
                                heroTag: 'coordinator-dashboard-home-avatar',
                                showCameraBadge: false,
                              );
                            }),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Obx(() {
                          final profile = controller.coordinatorProfile.value;
                          final referralCode = profile?.referralCode ?? '';
                          return Material(
                            color: const Color(0xFFF4EED7),
                            borderRadius: BorderRadius.circular(18),
                            child: InkWell(
                              onTap: () =>
                                  Get.toNamed(AppRoutes.coordinatorIdCard),
                              borderRadius: BorderRadius.circular(18),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Expanded(
                                          child: Text(
                                            'PESI · ID',
                                            style: TextStyle(
                                              color: AppColors.navy,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: .7,
                                            ),
                                          ),
                                        ),
                                        _CoordinatorStatusPill(
                                          status:
                                              profile?.status ??
                                              (controller
                                                      .isLoadingCoordinatorProfile
                                                      .value
                                                  ? 'Loading'
                                                  : 'Unavailable'),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 18,
                                          backgroundColor:
                                              AppColors.profileIconBackground,
                                          foregroundColor: AppColors.navy,
                                          child: Text(
                                            profile?.name.trim().isNotEmpty ==
                                                    true
                                                ? profile!.name
                                                      .trim()[0]
                                                      .toUpperCase()
                                                : 'C',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 9),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                profile?.name ?? 'Coordinator',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: AppColors.navyDark,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 14,
                                                ),
                                              ),
                                              Text(
                                                '${profile?.id ?? 'ID unavailable'} · Since ${CoordinatorDashboardController.memberSinceLabel}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: AppColors.navy
                                                      .withValues(alpha: .72),
                                                  fontSize: 10,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 9,
                                      ),
                                      child: Divider(
                                        height: 1,
                                        color: AppColors.navy.withValues(
                                          alpha: .14,
                                        ),
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'REFERRAL',
                                                style: TextStyle(
                                                  color: AppColors.navy
                                                      .withValues(alpha: .65),
                                                  fontSize: 10,
                                                  letterSpacing: .6,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              Text(
                                                referralCode.isEmpty ||
                                                        referralCode == '-'
                                                    ? 'Not available'
                                                    : referralCode,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: AppColors.navyDark,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (referralCode.isNotEmpty &&
                                            referralCode != '-')
                                          IconButton(
                                            constraints: const BoxConstraints(
                                              minWidth: 28,
                                              minHeight: 28,
                                            ),
                                            padding: EdgeInsets.zero,
                                            tooltip: 'Copy referral code',
                                            onPressed: () async {
                                              await Clipboard.setData(
                                                ClipboardData(
                                                  text: referralCode,
                                                ),
                                              );
                                              Get.snackbar(
                                                'Copied',
                                                'Referral code copied',
                                              );
                                            },
                                            icon: const Icon(
                                              Icons.copy_rounded,
                                              size: 15,
                                            ),
                                            color: AppColors.navy,
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                        Obx(
                          () => controller.isSessionExpired.value
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 16),
                                  child: SessionExpiredNotice(
                                    onSignInAgain: controller.signInAgain,
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _QuickAction(
                              title: 'ID Card',
                              icon: Icons.badge_outlined,
                              onTap: () =>
                                  Get.toNamed(AppRoutes.coordinatorIdCard),
                            ),
                            const SizedBox(width: 5),
                            _QuickAction(
                              title: 'Add Client',
                              icon: Icons.person_add_alt_1_outlined,
                              onTap: () => Get.toNamed(AppRoutes.clientForm),
                            ),
                            const SizedBox(width: 5),
                            _QuickAction(
                              title: 'Company',
                              icon: Icons.home_work_outlined,
                              onTap: () => Get.toNamed(
                                AppRoutes.coordinatorHome,
                                arguments: 2,
                              ),
                            ),
                            const SizedBox(width: 5),
                            _QuickAction(
                              title: 'Documents',
                              icon: Icons.description_outlined,
                              onTap: () => Get.toNamed(
                                AppRoutes.coordinatorHome,
                                arguments: 1,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'My clients',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _selectTab(1),
                              style: TextButton.styleFrom(
                                minimumSize: Size.zero,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'View all',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  SizedBox(width: 3),
                                  Icon(Icons.arrow_forward, size: 13),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Obx(() {
                          if (shared.isLoadingClients.value) {
                            return const CoordinatorClientsLoadingSkeleton();
                          }
                          if (shared.clientErrorMessage.value.isNotEmpty) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(shared.clientErrorMessage.value),
                                const SizedBox(height: 8),
                                AppButton(
                                  label: 'Retry',
                                  onPressed: shared.loadClients,
                                ),
                              ],
                            );
                          }
                          if (shared.clients.isEmpty) {
                            return const Text(
                              'No clients yet. Add your first client.',
                            );
                          }
                          return Column(
                            children: [
                              for (final (index, client)
                                  in shared.clients.take(4).indexed) ...[
                                if (index > 0) const SizedBox(height: 7),
                                CoordinatorClientSummaryCard(
                                  client: client,
                                  onTap: () => Get.toNamed(
                                    AppRoutes.clientDetails,
                                    arguments: {
                                      'client': client,
                                      'index': index,
                                    },
                                  ),
                                ),
                              ],
                            ],
                          );
                        }),
                      ],
                    ),
                  ),
                if (controller.selectedTab.value == 1 ||
                    controller.clientsTabOpened.value)
                  const CoordinatorClientsView(embedded: true)
                else
                  const SizedBox.shrink(),
                const CoordinatorProfileView(),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: selectedTab,
            onDestinationSelected: _selectTab,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined, size: 18),
                selectedIcon: Icon(Icons.home, size: 18),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.people_outline, size: 18),
                selectedIcon: Icon(Icons.people, size: 18),
                label: 'Clients',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline, size: 18),
                selectedIcon: Icon(Icons.person, size: 18),
                label: 'Profile',
              ),
            ],
          ),
        ),
      );
    });
  }

  void _selectTab(int index) {
    if (index == 1 && !Get.isRegistered<CoordinatorClientsController>()) {
      Get.put(CoordinatorClientsController());
    }
    controller.changeTab(index);
  }

  Future<void> _refreshHome(CoordinatorController shared) async {
    await Future.wait([
      controller.loadCoordinatorProfile(),
      shared.loadClients(),
    ]);
  }
}

class _QuickAction extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const _QuickAction({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: Container(
            height: 54,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: AppColors.border),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: AppColors.navy, size: 18),
                const SizedBox(height: 2),
                Text(
                  title,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CoordinatorStatusPill extends StatelessWidget {
  final String status;

  const _CoordinatorStatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final normalizedStatus = status.toLowerCase();
    final isActive =
        normalizedStatus == 'active' ||
        normalizedStatus == 'approved' ||
        normalizedStatus == 'verified';
    final color = isActive ? AppColors.green : AppColors.amber;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 8,
          fontWeight: FontWeight.w700,
          letterSpacing: .3,
        ),
      ),
    );
  }
}
