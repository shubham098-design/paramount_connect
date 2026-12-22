import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_back_header.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/info_note.dart';
import '../../../../core/widgets/status_chip.dart';
import '../controllers/proposal_details_controller.dart';
import '../models/client_proposal_data.dart';

class ProposalDetailsView extends GetView<ProposalDetailsController> {
  const ProposalDetailsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final proposal = controller.proposal.value;
      return Scaffold(
        body: SafeArea(
          child: proposal == null
              ? _buildLoadState()
              : RefreshIndicator(
                  onRefresh: controller.loadProposal,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: [
                      AppBackHeader(
                        'Proposal Details',
                        subtitle: proposal.clientName,
                      ),
                      const SizedBox(height: 16),
                      AppCard(
                        child: Column(
                          children: [
                            _DetailRow('Client', proposal.clientName),
                            const Divider(),
                            _DetailRow('City', proposal.city),
                            const Divider(),
                            _DetailRow('Proposal city', proposal.proposalCity),
                            const Divider(),
                            _DetailRow(
                              'Proposal location',
                              proposal.proposalLocation,
                            ),
                            const Divider(),
                            _DetailRow('Proposal type', proposal.proposalType),
                            const Divider(),
                            _DetailRow(
                              'Proposal status',
                              _formatStatus(proposal.proposalStatus),
                              isStatus: true,
                            ),
                            const Divider(),
                            _DetailRow('Added by', _coordinatorLabel(proposal)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _buildCallCard(proposal),
                      const SizedBox(height: 12),
                      InfoNote(
                        proposal.coordinatorCode == '—'
                            ? 'Your proposal is managed directly with PESI. Contact PESI support for changes.'
                            : 'To change your proposal details, ask your coordinator. Edits sync to Admin.',
                      ),
                      if (controller.errorMessage.value.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _buildRefreshError(controller.errorMessage.value),
                      ],
                    ],
                  ),
                ),
        ),
      );
    });
  }

  Widget _buildLoadState() {
    return Column(
      children: [
        const AppBackHeader('Proposal Details'),
        Expanded(
          child: Center(
            child: controller.isLoading.value
                ? const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Loading proposal details...'),
                    ],
                  )
                : Padding(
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
                          'Could not load proposal details',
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
                          onPressed: controller.loadProposal,
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildCallCard(ClientProposalData proposal) {
    final alreadyRequested = proposal.callSlotRequestedAt != null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '15-Day Conference Call',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text(
            _callSummary(proposal),
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          AppButton(
            label: alreadyRequested ? 'Request sent' : 'Request Call Slot',
            outlined: true,
            loading: controller.isRequestingCallSlot.value,
            onPressed: alreadyRequested ? null : controller.requestCallSlot,
          ),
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
              'Could not refresh proposal: $message',
              style: const TextStyle(color: AppColors.red, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  String _coordinatorLabel(ClientProposalData proposal) {
    if (proposal.coordinatorCode == '—') return proposal.coordinatorName;
    return '${proposal.coordinatorName} (${proposal.coordinatorCode})';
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

  String _callSummary(ClientProposalData proposal) {
    if (proposal.callStatus == 'done') return 'Conference call completed';
    if (proposal.scheduledAt != null) {
      return 'Scheduled for ${_formatDate(proposal.scheduledAt!)}';
    }
    if (proposal.callSlotRequestedAt != null) {
      return 'Call slot requested on ${_formatDate(proposal.callSlotRequestedAt!)}';
    }
    if (proposal.dueInDays != null) {
      if (proposal.dueInDays! <= 0) return 'Conference call due today';
      final unit = proposal.dueInDays == 1 ? 'day' : 'days';
      return 'Conference call due in ${proposal.dueInDays} $unit';
    }
    if (proposal.callStatus == 'scheduled') return 'Conference call scheduled';
    if (proposal.callStatus == 'due') return 'Conference call is due';
    return 'Conference call not scheduled yet';
  }

  String _formatDate(DateTime date) {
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
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isStatus;

  const _DetailRow(this.label, this.value, {this.isStatus = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: AppColors.muted)),
          const SizedBox(width: 12),
          Flexible(
            child: Align(
              alignment: Alignment.centerRight,
              child: isStatus
                  ? StatusChip(value)
                  : Text(
                      value,
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
