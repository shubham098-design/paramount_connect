import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../routes/app_routes.dart';
import '../controllers/client_profile_controller.dart';

class ClientProfileEditView extends GetView<ClientProfileController> {
  const ClientProfileEditView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.profileBackground,
      appBar: AppBar(
        title: const Text('Edit Profile'),
        backgroundColor: AppColors.profileBackground,
        elevation: 0,
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
          children: [
            Center(
              child: Stack(
                children: [
                  SizedBox(
                    width: 104,
                    height: 104,
                    child: ClipOval(
                      child: controller.photoBytes.value == null
                          ? ColoredBox(
                              color: AppColors.navy,
                              child: Center(
                                child: Text(
                                  controller.name.text.isEmpty
                                      ? 'C'
                                      : controller.name.text[0].toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 30,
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
                  if (controller.isProcessingPhoto.value)
                    const SizedBox(
                      width: 104,
                      height: 104,
                      child: ClipOval(
                        child: ColoredBox(
                          color: Colors.black54,
                          child: Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: IconButton.filled(
                      onPressed: controller.isProcessingPhoto.value
                          ? null
                          : controller.pickAndUploadPhoto,
                      icon: const Icon(Icons.camera_alt_outlined),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            TextButton(
              onPressed: controller.isProcessingPhoto.value
                  ? null
                  : controller.pickAndUploadPhoto,
              child: const Text('Change photo'),
            ),
            const SizedBox(height: 8),
            AppTextField(label: 'Name', controller: controller.name),
            const SizedBox(height: 12),
            AppTextField(label: 'City', controller: controller.city),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Proposal city',
              controller: controller.proposalCity,
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Proposal location',
              controller: controller.proposalLocation,
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Proposal type',
              controller: controller.proposalType,
            ),
            const SizedBox(height: 20),
            AppButton(
              label: 'Save Profile',
              loading: controller.isSaving.value,
              onPressed: () async {
                await controller.save();
                if (Get.currentRoute == AppRoutes.clientProfileEdit) {
                  Get.back();
                }
              },
            ),
          ],
        );
      }),
    );
  }
}
