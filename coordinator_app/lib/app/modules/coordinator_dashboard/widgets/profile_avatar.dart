import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';

class ProfileAvatar extends StatelessWidget {
  final File? image;
  final String? imageUrl;
  final String name;
  final double size;
  final bool isLoading;
  final bool showCameraBadge;
  final double borderWidth;
  final String heroTag;
  final VoidCallback? onPhotoTap;

  const ProfileAvatar({
    super.key,
    required this.name,
    required this.size,
    required this.heroTag,
    this.image,
    this.imageUrl,
    this.isLoading = false,
    this.showCameraBadge = false,
    this.borderWidth = 0,
    this.onPhotoTap,
  });

  bool get _hasPhoto => image != null || (imageUrl?.isNotEmpty ?? false);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: onPhotoTap,
              onLongPress: _hasPhoto ? () => _openPreview(context) : null,
              onDoubleTap: _hasPhoto ? () => _openPreview(context) : null,
              child: Container(
                padding: EdgeInsets.all(borderWidth),
                decoration: BoxDecoration(
                  color: AppColors.onNavy,
                  shape: BoxShape.circle,
                  boxShadow: borderWidth > 0
                      ? const [
                          BoxShadow(
                            color: AppColors.profileAvatarShadow,
                            blurRadius: 16,
                            offset: Offset(0, 6),
                          ),
                        ]
                      : null,
                ),
                child: ClipOval(
                  child: Hero(tag: heroTag, child: _photoContent(context)),
                ),
              ),
            ),
          ),
          if (showCameraBadge && onPhotoTap != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: Material(
                color: AppColors.onNavy,
                shape: const CircleBorder(),
                elevation: 3,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onPhotoTap,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      Icons.camera_alt_rounded,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ),
          if (isLoading)
            Positioned.fill(
              child: ClipOval(
                child: ColoredBox(
                  color: AppColors.profileAvatarShadow,
                  child: Center(
                    child: SizedBox(
                      width: size * 0.28,
                      height: size * 0.28,
                      child: const CircularProgressIndicator(
                        strokeWidth: 3,
                        color: AppColors.onNavy,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _photoContent(BuildContext context) {
    final localImage = image;
    if (localImage != null) {
      return Image.file(
        localImage,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _initial(context),
      );
    }

    final networkUrl = imageUrl;
    if (networkUrl != null && networkUrl.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: networkUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        placeholder: (_, _) => _initial(context),
        errorWidget: (_, _, _) => _initial(context),
      );
    }
    return _initial(context);
  }

  Widget _initial(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return ColoredBox(
      color: colors.primaryContainer,
      child: Center(
        child: Text(
          initial,
          style: GoogleFonts.inter(
            color: colors.onPrimaryContainer,
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  void _openPreview(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ProfilePhotoPreview(
          image: image,
          imageUrl: imageUrl,
          heroTag: heroTag,
        ),
      ),
    );
  }
}

class _ProfilePhotoPreview extends StatelessWidget {
  final File? image;
  final String? imageUrl;
  final String heroTag;

  const _ProfilePhotoPreview({
    required this.image,
    required this.imageUrl,
    required this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final photo = image;
    final url = imageUrl;
    final Widget content;
    if (photo != null) {
      content = Image.file(photo, fit: BoxFit.contain);
    } else {
      content = CachedNetworkImage(
        imageUrl: url!,
        fit: BoxFit.contain,
        placeholder: (_, _) => const Center(child: CircularProgressIndicator()),
        errorWidget: (_, _, _) => const Icon(
          Icons.broken_image_outlined,
          color: AppColors.onNavy,
          size: 48,
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.navyDark,
      appBar: AppBar(
        backgroundColor: AppColors.navyDark,
        foregroundColor: AppColors.onNavy,
        elevation: 0,
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 4,
          child: Hero(tag: heroTag, child: content),
        ),
      ),
    );
  }
}
