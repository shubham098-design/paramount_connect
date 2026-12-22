import 'package:flutter/material.dart';
import '../theme/app_text_styles.dart';

class AppBackHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final bool showBackButton;
  const AppBackHeader(
    this.title, {
    super.key,
    this.subtitle,
    this.onBack,
    this.showBackButton = true,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (showBackButton)
          IconButton(
            onPressed: onBack ?? () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          )
        else
          const SizedBox(width: 48),
        if (showBackButton) const SizedBox(width: 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextStyles.title),
              if (subtitle != null)
                Text(subtitle!, style: AppTextStyles.subtitle),
            ],
          ),
        ),
      ],
    );
  }
}
