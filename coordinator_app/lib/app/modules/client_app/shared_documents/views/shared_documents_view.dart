import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/widgets/app_back_header.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/info_note.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../../data/models/client_company_credential_model.dart';
import '../controllers/shared_documents_controller.dart';

class SharedDocumentsView extends GetView<SharedDocumentsController> {
  const SharedDocumentsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Obx(
          () => RefreshIndicator(
            onRefresh: controller.load,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const AppBackHeader('Shared Documents', subtitle: 'From PESI'),
                const SizedBox(height: 16),
                const InfoNote(
                  'Request company information directly. PESI reviews every request before sharing.',
                ),
                const SizedBox(height: 14),
                if (controller.isLoading.value && controller.documents.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (controller.errorMessage.isNotEmpty)
                  AppCard(
                    child: Column(
                      children: [
                        Text(
                          controller.errorMessage.value,
                          textAlign: TextAlign.center,
                        ),
                        TextButton(
                          onPressed: controller.load,
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                const _SectionHeading('Request company information'),
                const SizedBox(height: 8),
                if (!controller.isLoading.value &&
                    controller.requestableCredentials.isEmpty)
                  const AppCard(
                    child: Text(
                      'No company information is available to request yet.',
                    ),
                  )
                else
                  ...controller.requestableCredentials.map(
                    (credential) => _CompanyCredentialCard(
                      credential: credential,
                      controller: controller,
                    ),
                  ),
                const SizedBox(height: 18),
                const _SectionHeading('Your shared documents'),
                const SizedBox(height: 8),
                if (!controller.isLoading.value && controller.documents.isEmpty)
                  const AppCard(
                    child: Text('No documents have been shared with you yet.'),
                  )
                else
                  ...controller.documents.map(
                    (document) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    document.label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  StatusChip(
                                    document.isApproved
                                        ? document.fileAvailable
                                              ? 'Available'
                                              : 'Approved'
                                        : document.status == 'rejected'
                                        ? 'Rejected'
                                        : 'Pending',
                                  ),
                                ],
                              ),
                            ),
                            if (document.isApproved && document.fileAvailable)
                              Obx(() {
                                final isOpening =
                                    controller.activeDocumentKey.value ==
                                    document.key;
                                return AppButton(
                                  label: 'View',
                                  outlined: true,
                                  loading: isOpening,
                                  onPressed: isOpening
                                      ? null
                                      : () => controller.openDocument(document),
                                );
                              }),
                          ],
                        ),
                      ),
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

class _SectionHeading extends StatelessWidget {
  final String title;

  const _SectionHeading(this.title);

  @override
  Widget build(BuildContext context) {
    return Text(title, style: const TextStyle(fontWeight: FontWeight.w700));
  }
}

class _CompanyCredentialCard extends StatelessWidget {
  final ClientCompanyCredentialModel credential;
  final SharedDocumentsController controller;

  const _CompanyCredentialCard({
    required this.credential,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final statusLabel = switch (credential.status) {
      'pending' => 'Pending review',
      'approved' => credential.hasFile ? 'Available' : 'Approved',
      'rejected' => 'Request again',
      _ => 'Not requested',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        child: Row(
          children: [
            const Icon(Icons.business_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    credential.label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  StatusChip(statusLabel),
                ],
              ),
            ),
            if (credential.canRequest)
              Obx(() {
                final isRequesting =
                    controller.activeRequestKey.value == credential.key;
                return AppButton(
                  label: credential.status == 'rejected'
                      ? 'Request again'
                      : 'Request',
                  outlined: true,
                  loading: isRequesting,
                  onPressed: isRequesting
                      ? null
                      : () => controller.requestCompanyInfo(credential),
                );
              }),
          ],
        ),
      ),
    );
  }
}
