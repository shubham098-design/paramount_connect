import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/config/app_features.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/info_note.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../../data/models/coordinator_document_model.dart';
import '../controllers/documents_controller.dart';

class DocumentsView extends GetView<DocumentsController> {
  const DocumentsView({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Obx(() {
        final documents = controller.documents.toList(growable: false);
        final uploadedCount = documents
            .where((document) => document.status != 'missing')
            .length;
        final verifiedCount = documents
            .where((document) => document.status == 'verified')
            .length;

        return RefreshIndicator(
          onRefresh: controller.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              _PageHeader(),
              const SizedBox(height: 20),
              _DocumentOverview(
                total: documents.length,
                uploaded: uploadedCount,
                verified: verifiedCount,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Required documents',
                      style: AppTextStyles.section,
                    ),
                  ),
                  if (documents.isNotEmpty)
                    Text(
                      '$uploadedCount of ${documents.length} uploaded',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (controller.isLoading.value && documents.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (controller.errorMessage.value.isNotEmpty &&
                  documents.isEmpty)
                AppCard(
                  child: Column(
                    children: [
                      const Icon(
                        Icons.cloud_off_outlined,
                        color: AppColors.red,
                        size: 32,
                      ),
                      const SizedBox(height: 10),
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
                )
              else if (documents.isEmpty)
                const AppCard(
                  child: Text(
                    'No document types are configured for your account.',
                  ),
                )
              else
                ...documents.map(
                  (document) =>
                      _DocumentCard(document: document, controller: controller),
                ),
              if (controller.errorMessage.value.isNotEmpty &&
                  documents.isNotEmpty) ...[
                const SizedBox(height: 8),
                AppCard(
                  child: Text(
                    'Could not refresh document statuses: ${controller.errorMessage.value}',
                    style: const TextStyle(color: AppColors.red),
                  ),
                ),
              ],
              if (AppFeatures.coordinatorDocumentUploadsEnabled) ...[
                const SizedBox(height: 16),
                AppButton(
                  label: _uploadButtonLabel(documents),
                  loading: controller.isUploading.value,
                  onPressed:
                      controller.isUploading.value ||
                          controller.openingType.value != null ||
                          documents.every((document) => !document.canUpload)
                      ? null
                      : () => _chooseDocument(documents),
                  icon: Icons.cloud_upload_outlined,
                ),
                const SizedBox(height: 12),
                const InfoNote(
                  'Upload PDF or DOCX files up to 5 MB. Admin reviews every document.',
                ),
              ] else
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: InfoNote('Document uploads are temporarily disabled.'),
                ),
            ],
          ),
        );
      }),
    );
  }

  String _uploadButtonLabel(List<CoordinatorDocumentModel> documents) {
    if (controller.isUploading.value) return 'Uploading document...';
    if (documents.any((document) => document.status == 'missing')) {
      return 'Upload missing document';
    }
    return 'Upload or replace document';
  }

  Future<void> _chooseDocument(List<CoordinatorDocumentModel> documents) async {
    final candidates = documents
        .where((document) => document.canUpload)
        .toList();
    if (candidates.isEmpty) return;

    final selected = await Get.dialog<CoordinatorDocumentModel>(
      AlertDialog(
        title: const Text('Choose a document'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: candidates.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final document = candidates[index];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(document.label),
                subtitle: Text(document.displayStatus),
                trailing: const Icon(Icons.upload_file_outlined),
                onTap: () => Get.back(result: document),
              );
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
        ],
      ),
    );
    if (selected != null) await controller.uploadDocument(selected);
  }
}

class _PageHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          tooltip: 'Go back',
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'COORDINATOR PORTAL',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text('Documents', style: AppTextStyles.title),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Refresh document status',
          onPressed: () => Get.find<DocumentsController>().load(),
          icon: const Icon(Icons.refresh),
        ),
      ],
    );
  }
}

class _DocumentOverview extends StatelessWidget {
  final int total;
  final int uploaded;
  final int verified;

  const _DocumentOverview({
    required this.total,
    required this.uploaded,
    required this.verified,
  });

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? 0.0 : uploaded / total;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.navy, AppColors.navyDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: .18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.folder_copy_outlined,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Document center',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      verified == total && total > 0
                          ? 'All documents are verified'
                          : 'Track uploads and Admin review',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .78),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '$uploaded/$total',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 19,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: .2),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFF86EFAC),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _OverviewLabel(
                icon: Icons.upload_file_outlined,
                label: '$uploaded uploaded',
              ),
              const SizedBox(width: 18),
              _OverviewLabel(
                icon: Icons.verified_outlined,
                label: '$verified verified',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverviewLabel extends StatelessWidget {
  final IconData icon;
  final String label;

  const _OverviewLabel({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: Colors.white.withValues(alpha: .82)),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: .9),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _DocumentCard extends StatelessWidget {
  final CoordinatorDocumentModel document;
  final DocumentsController controller;

  const _DocumentCard({required this.document, required this.controller});

  @override
  Widget build(BuildContext context) {
    final hasFile = document.fileName != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(15),
        border: Border.all(
          color: document.status == 'rejected'
              ? AppColors.red.withValues(alpha: .35)
              : AppColors.border,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.navy.withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _documentIcon(document.fileName),
                    color: AppColors.navy,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      document.label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        height: 1.25,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusChip(document.displayStatus),
              ],
            ),
            if (hasFile) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.attach_file, size: 15, color: AppColors.muted),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      document.fileName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
            if (document.reviewNote?.isNotEmpty == true) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.red.withValues(alpha: .07),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      color: AppColors.red,
                      size: 17,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        document.reviewNote!,
                        style: const TextStyle(
                          color: AppColors.red,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (hasFile || document.canUpload) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (hasFile)
                    Expanded(
                      child: Obx(() {
                        final isOpening =
                            controller.openingType.value == document.type;
                        return OutlinedButton.icon(
                          onPressed:
                              controller.openingType.value != null ||
                                  controller.isUploading.value
                              ? null
                              : () => controller.openDocument(document),
                          icon: isOpening
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.visibility_outlined, size: 18),
                          label: Text(
                            isOpening ? 'Opening...' : 'View document',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.navy,
                            side: BorderSide(color: AppColors.border),
                            minimumSize: const Size(0, 42),
                          ),
                        );
                      }),
                    ),
                  if (AppFeatures.coordinatorDocumentUploadsEnabled &&
                      hasFile &&
                      document.canUpload)
                    const SizedBox(width: 8),
                  if (AppFeatures.coordinatorDocumentUploadsEnabled &&
                      document.canUpload)
                    Obx(() {
                      final isUploading =
                          controller.uploadingType.value == document.type;
                      return IconButton.filledTonal(
                        tooltip: hasFile
                            ? 'Replace document'
                            : 'Upload document',
                        onPressed:
                            controller.isUploading.value ||
                                controller.openingType.value != null
                            ? null
                            : () => controller.uploadDocument(document),
                        icon: isUploading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                hasFile
                                    ? Icons.swap_horiz
                                    : Icons.cloud_upload_outlined,
                              ),
                      );
                    }),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  IconData _documentIcon(String? fileName) {
    final extension = fileName?.split('.').last.toLowerCase();
    return extension == 'docx'
        ? Icons.article_outlined
        : Icons.picture_as_pdf_outlined;
  }
}
