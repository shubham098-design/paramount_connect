import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/logout_confirmation_dialog.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../coordinator_dashboard/widgets/coordinator_loading_skeleton.dart';
import '../../../../routes/app_routes.dart';
import '../controllers/client_home_controller.dart';
import '../models/client_dashboard_data.dart';
import '../../client_profile/views/client_profile_view.dart';

class ClientHomeView extends StatefulWidget {
  const ClientHomeView({super.key});

  @override
  State<ClientHomeView> createState() => _ClientHomeViewState();
}

class _ClientHomeViewState extends State<ClientHomeView> {
  int _selectedIndex = 0;

  Future<bool> _onWillPop() async {
    if (_selectedIndex != 0) {
      setState(() => _selectedIndex = 0);
      return false;
    }

    final shouldExit = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Exit app?'),
        content: const Text('Do you want to close Paramount?'),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Exit'),
          ),
        ],
      ),
    );
    return shouldExit ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return
    // ignore: deprecated_member_use
    WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        body: IndexedStack(
          index: _selectedIndex,
          children: const [_ClientHomeTab(), ClientProfileView()],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) {
            setState(() => _selectedIndex = index);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined, size: 18),
              selectedIcon: Icon(Icons.home, size: 18),
              label: 'Home',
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
  }
}

class _ClientHomeTab extends GetView<ClientHomeController> {
  const _ClientHomeTab();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final dashboard = controller.dashboard.value;
      return Scaffold(
        body: SafeArea(
          child: dashboard == null
              ? _buildLoadState()
              : RefreshIndicator(
                  onRefresh: controller.loadDashboard,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: [
                      _buildHeader(dashboard),
                      if (controller.errorMessage.value.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _buildRefreshError(controller.errorMessage.value),
                      ],
                      const SizedBox(height: 18),
                      Text(
                        dashboard.hasCoordinator
                            ? 'Your Coordinator'
                            : 'Your PESI account',
                        style: AppTextStyles.section,
                      ),
                      const SizedBox(height: 8),
                      _buildCoordinatorCard(dashboard),
                      const SizedBox(height: 14),
                      _buildProposalCard(dashboard),
                      const SizedBox(height: 14),
                      AppButton(
                        label: 'View Proposal Details',
                        onPressed: () => Get.toNamed(AppRoutes.proposalDetails),
                      ),
                      const SizedBox(height: 8),
                      AppButton(
                        label: 'Shared Documents',
                        outlined: true,
                        onPressed: () => Get.toNamed(AppRoutes.sharedDocuments),
                      ),
                    ],
                  ),
                ),
        ),
      );
    });
  }

  Widget _buildLoadState() {
    if (controller.isLoading.value) {
      return const _ClientHomeLoadingSkeleton();
    }
    return Column(
      children: [
        _buildHeader(null),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_off_outlined,
                    size: 44,
                    color: AppColors.muted,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Could not load your dashboard',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    controller.errorMessage.value,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 16),
                  AppButton(
                    label: 'Try again',
                    onPressed: controller.loadDashboard,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(ClientDashboardData? dashboard) {
    final name = dashboard?.clientName ?? 'Client dashboard';
    final initial = dashboard == null || dashboard.clientName.isEmpty
        ? 'C'
        : dashboard.clientName.substring(0, 1).toUpperCase();
    return Row(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: AppColors.navy,
          foregroundColor: Colors.white,
          child: controller.profilePhotoBytes.value == null
              ? Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                )
              : ClipOval(
                  child: Image.memory(
                    controller.profilePhotoBytes.value!,
                    width: 48,
                    height: 48,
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
                name,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              if (dashboard != null)
                Text(
                  dashboard.clientCity,
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.navy.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text(
            'Client',
            style: TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Log out',
          onPressed: _confirmLogout,
          icon: const Icon(Icons.logout),
        ),
      ],
    );
  }

  Widget _buildCoordinatorCard(ClientDashboardData dashboard) {
    if (!dashboard.hasCoordinator) {
      return const AppCard(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
              child: Icon(Icons.business_outlined),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'You are connected directly with PESI. Manage your proposal and requests from this account.',
                style: TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
      );
    }
    final location = [
      if (dashboard.coordinatorCode != '—') dashboard.coordinatorCode,
      if (dashboard.coordinatorCity != '—') dashboard.coordinatorCity,
    ].join(' · ');
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: AppColors.navy,
            foregroundColor: Colors.white,
            child: Icon(Icons.support_agent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dashboard.coordinatorName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (location.isNotEmpty)
                  Text(
                    location,
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                if (dashboard.coordinatorMobile.isNotEmpty)
                  Text(
                    dashboard.coordinatorMobile,
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProposalCard(ClientDashboardData dashboard) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('My Proposal', style: AppTextStyles.section),
              StatusChip(_formatStatus(dashboard.proposalStatus)),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              _ProposalChip(label: dashboard.proposalCity),
              _ProposalChip(label: dashboard.proposalLocation),
              _ProposalChip(label: dashboard.proposalType),
            ],
          ),
          const SizedBox(height: 16),
          ...dashboard.timeline.indexed.map((entry) {
            final (index, item) = entry;
            return _TimelineItem(
              done: item.state == 'done',
              number: item.state == 'done' ? '✓' : '${index + 1}',
              title: _timelineTitle(item.key),
              subtitle: _timelineSubtitle(item),
              accent: item.state == 'upcoming'
                  ? AppColors.muted
                  : AppColors.amber,
            );
          }),
        ],
      ),
    );
  }

  Widget _buildRefreshError(String message) {
    return AppCard(
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.red),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Could not refresh dashboard: $message',
              style: const TextStyle(color: AppColors.red, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  String _formatStatus(String status) {
    return status
        .split('_')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }

  String _timelineTitle(String key) {
    switch (key) {
      case 'registered':
        return 'Account created';
      case 'conference_call':
        return '15-day conference call';
      case 'agreement':
        return 'Agreement signing';
      default:
        return _formatStatus(key);
    }
  }

  String? _timelineSubtitle(ClientTimelineItem item) {
    if (item.state == 'done') return 'Completed';
    if (item.key == 'conference_call' && item.dueInDays != null) {
      if (item.dueInDays! <= 0) return 'Due today';
      final unit = item.dueInDays == 1 ? 'day' : 'days';
      return 'Due in ${item.dueInDays} $unit';
    }
    if (item.state == 'upcoming') return 'Upcoming';
    return null;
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

class _ClientHomeLoadingSkeleton extends StatelessWidget {
  const _ClientHomeLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return CoordinatorShimmer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth - 40;
          return ListView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  const CoordinatorSkeletonBlock(
                    width: 48,
                    height: 48,
                    radius: 24,
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      CoordinatorSkeletonBlock(width: 150, height: 16),
                      SizedBox(height: 8),
                      CoordinatorSkeletonBlock(width: 90, height: 12),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 24),
              CoordinatorSkeletonBlock(width: width, height: 18),
              const SizedBox(height: 10),
              CoordinatorSkeletonBlock(width: width, height: 88, radius: 16),
              const SizedBox(height: 14),
              CoordinatorSkeletonBlock(width: width, height: 300, radius: 16),
              const SizedBox(height: 14),
              CoordinatorSkeletonBlock(width: width, height: 52, radius: 14),
              const SizedBox(height: 8),
              CoordinatorSkeletonBlock(width: width, height: 52, radius: 14),
            ],
          );
        },
      ),
    );
  }
}

class _ProposalChip extends StatelessWidget {
  final String label;
  const _ProposalChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.scaffold,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.navy,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _TimelineItem extends StatelessWidget {
  final bool done;
  final String number;
  final String title;
  final String? subtitle;
  final Color accent;

  const _TimelineItem({
    required this.done,
    required this.number,
    required this.title,
    this.subtitle,
    this.accent = AppColors.navy,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: done ? AppColors.green : accent,
            foregroundColor: Colors.white,
            child: Text(
              number,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      color: AppColors.amber,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
