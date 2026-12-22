import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_back_header.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/info_note.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../../data/models/company_credential_model.dart';
import '../controllers/credentials_controller.dart';

class CredentialsView extends GetView<CredentialsController> {
  const CredentialsView({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Obx(
        () => RefreshIndicator(
          onRefresh: controller.load,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const AppBackHeader('Company Information'),
              const SizedBox(height: 12),
              const InfoNote(
                'Request company information for your coordinator account. Admin approval unlocks the details here.',
              ),
              const SizedBox(height: 14),
              if (controller.isLoading.value && controller.credentials.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (controller.errorMessage.isNotEmpty)
                _LoadError(
                  message: controller.errorMessage.value,
                  onRetry: controller.load,
                )
              else if (controller.credentials.isEmpty)
                const AppCard(
                  child: Text('No company information is available.'),
                )
              else
                ...controller.credentials.map(
                  (credential) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _CredentialCard(
                      credential: credential,
                      loading: controller.activeRequestKeys.contains(
                        credential.key,
                      ),
                      fileLoading:
                          controller.activeFileKey.value == credential.key,
                      onRequest: () => controller.requestShare(credential),
                      onOpenFile: () =>
                          controller.openCredentialFile(credential),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Text('My Share Requests', style: AppTextStyles.section),
              const SizedBox(height: 8),
              if (controller.requests.isEmpty && !controller.isLoading.value)
                const AppCard(child: Text('No share requests yet.'))
              else
                ...controller.requests.map(
                  (request) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  request.document,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  request.client,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusChip(request.status),
                        ],
                      ),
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

class _CredentialCard extends StatelessWidget {
  final CompanyCredentialModel credential;
  final bool loading;
  final bool fileLoading;
  final VoidCallback onRequest;
  final VoidCallback onOpenFile;

  const _CredentialCard({
    required this.credential,
    required this.loading,
    required this.fileLoading,
    required this.onRequest,
    required this.onOpenFile,
  });

  @override
  Widget build(BuildContext context) {
    final approved = credential.requestStatus == 'approved';
    final pending = credential.requestStatus == 'pending';
    final rejected = credential.requestStatus == 'rejected';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            credential.label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (credential.value.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              credential.value,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                approved
                    ? Icons.verified_outlined
                    : credential.hasFile
                    ? Icons.description_outlined
                    : Icons.lock_outline,
                size: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                approved
                    ? 'Approved by Admin'
                    : pending
                    ? 'Awaiting Admin approval'
                    : credential.hasFile
                    ? 'Document attached'
                    : 'Admin approval required',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (approved && credential.hasFile)
            AppButton(
              label: 'View document',
              outlined: true,
              loading: fileLoading,
              onPressed: fileLoading ? null : onOpenFile,
            )
          else if (!approved && credential.coordinatorCanRequest && !pending)
            AppButton(
              label: rejected ? 'Request again' : 'Request access',
              outlined: true,
              loading: loading,
              onPressed: loading ? null : onRequest,
            )
          else if (!approved && !pending && !credential.coordinatorCanRequest)
            Text(
              'Not available for sharing',
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;

  const _LoadError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
