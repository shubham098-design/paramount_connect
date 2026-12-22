import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_colors.dart';

enum ProfilePhotoAction { takePhoto, chooseFromGallery, removePhoto }

class PhotoPickerSheet extends StatelessWidget {
  final bool hasPhoto;

  const PhotoPickerSheet({super.key, required this.hasPhoto});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: colors.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Profile photo',
                style: GoogleFonts.inter(
                  color: colors.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            _PickerOption(
              icon: Icons.camera_alt_outlined,
              title: 'Take Photo',
              onTap: () => Get.back(result: ProfilePhotoAction.takePhoto),
            ),
            _PickerOption(
              icon: Icons.photo_library_outlined,
              title: 'Choose from Gallery',
              onTap: () =>
                  Get.back(result: ProfilePhotoAction.chooseFromGallery),
            ),
            if (hasPhoto)
              _PickerOption(
                icon: Icons.delete_outline,
                title: 'Remove Photo',
                color: colors.error,
                onTap: () => Get.back(result: ProfilePhotoAction.removePhoto),
              ),
            TextButton(
              onPressed: Get.back,
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final Color? color;

  const _PickerOption({
    required this.icon,
    required this.title,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = color ?? Theme.of(context).colorScheme.onSurface;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: color ?? AppColors.profileIconForeground),
      title: Text(
        title,
        style: GoogleFonts.inter(
          color: foreground,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      onTap: onTap,
    );
  }
}
