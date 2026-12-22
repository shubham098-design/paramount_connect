import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class CoordinatorShimmer extends StatefulWidget {
  final Widget child;

  const CoordinatorShimmer({super.key, required this.child});

  @override
  State<CoordinatorShimmer> createState() => _CoordinatorShimmerState();
}

class _CoordinatorShimmerState extends State<CoordinatorShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final highlightColor = isDark
        ? const Color(0xFF475569)
        : const Color(0xFFF8FAFC);

    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final shift = _controller.value * 3;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(-1.5 + shift, 0),
            end: Alignment(-0.5 + shift, 0),
            colors: [baseColor, highlightColor, baseColor],
            stops: const [0.35, 0.5, 0.65],
          ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}

class CoordinatorSkeletonBlock extends StatelessWidget {
  final double width;
  final double height;
  final double radius;

  const CoordinatorSkeletonBlock({
    super.key,
    required this.width,
    required this.height,
    this.radius = 6,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class CoordinatorDashboardLoadingSkeleton extends StatelessWidget {
  const CoordinatorDashboardLoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
      children: [
        CoordinatorShimmer(
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CoordinatorSkeletonBlock(width: 104, height: 12),
                        SizedBox(height: 2),
                        CoordinatorSkeletonBlock(width: 154, height: 21),
                      ],
                    ),
                  ),
                  const CoordinatorSkeletonBlock(
                    width: 34,
                    height: 34,
                    radius: 17,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4EED7),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CoordinatorSkeletonBlock(width: 62, height: 10),
                        Spacer(),
                        CoordinatorSkeletonBlock(
                          width: 68,
                          height: 17,
                          radius: 12,
                        ),
                      ],
                    ),
                    SizedBox(height: 10),
                    Row(
                      children: [
                        CoordinatorSkeletonBlock(
                          width: 36,
                          height: 36,
                          radius: 18,
                        ),
                        SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CoordinatorSkeletonBlock(width: 126, height: 14),
                              SizedBox(height: 5),
                              CoordinatorSkeletonBlock(width: 152, height: 10),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 9),
                      child: Divider(height: 1, color: AppColors.border),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CoordinatorSkeletonBlock(width: 58, height: 10),
                              SizedBox(height: 5),
                              CoordinatorSkeletonBlock(width: 92, height: 14),
                            ],
                          ),
                        ),
                        CoordinatorSkeletonBlock(
                          width: 28,
                          height: 28,
                          radius: 14,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: List.generate(
                  4,
                  (index) => Expanded(
                    child: Container(
                      height: 54,
                      margin: EdgeInsets.only(right: index == 3 ? 0 : 5),
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: colors.outlineVariant),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CoordinatorSkeletonBlock(
                            width: 18,
                            height: 18,
                            radius: 9,
                          ),
                          SizedBox(height: 4),
                          CoordinatorSkeletonBlock(width: 40, height: 9),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  CoordinatorSkeletonBlock(width: 82, height: 19),
                  Spacer(),
                  CoordinatorSkeletonBlock(width: 48, height: 14),
                ],
              ),
              const SizedBox(height: 7),
              const _ClientSummarySkeleton(animate: false),
            ],
          ),
        ),
      ],
    );
  }
}

class CoordinatorClientsLoadingSkeleton extends StatelessWidget {
  const CoordinatorClientsLoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) =>
      const _ClientSummarySkeleton(animate: true);
}

class _ClientSummarySkeleton extends StatelessWidget {
  final bool animate;

  const _ClientSummarySkeleton({required this.animate});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final card = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: const Row(
        children: [
          CoordinatorSkeletonBlock(width: 32, height: 32, radius: 16),
          SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CoordinatorSkeletonBlock(width: 104, height: 13),
                SizedBox(height: 5),
                CoordinatorSkeletonBlock(width: 108, height: 10),
              ],
            ),
          ),
          SizedBox(width: 6),
          CoordinatorSkeletonBlock(width: 66, height: 20, radius: 12),
        ],
      ),
    );
    return animate ? CoordinatorShimmer(child: card) : card;
  }
}

class CoordinatorProfileLoadingSkeleton extends StatelessWidget {
  const CoordinatorProfileLoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: CoordinatorShimmer(
        child: Column(
          children: [
            Row(
              children: [
                const CoordinatorSkeletonBlock(
                  width: 46,
                  height: 46,
                  radius: 23,
                ),
                const SizedBox(width: 9),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CoordinatorSkeletonBlock(width: 128, height: 17),
                      SizedBox(height: 7),
                      Row(
                        children: [
                          CoordinatorSkeletonBlock(
                            width: 72,
                            height: 22,
                            radius: 12,
                          ),
                          SizedBox(width: 5),
                          CoordinatorSkeletonBlock(
                            width: 58,
                            height: 22,
                            radius: 12,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const CoordinatorSkeletonBlock(
                  width: 36,
                  height: 36,
                  radius: 18,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CoordinatorSkeletonBlock(width: 74, height: 10),
                        SizedBox(height: 4),
                        CoordinatorSkeletonBlock(width: 116, height: 16),
                      ],
                    ),
                  ),
                  CoordinatorSkeletonBlock(width: 30, height: 30, radius: 15),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  const _ProfileCategorySkeleton(
                    titleWidth: 132,
                    subtitleWidth: 164,
                  ),
                  Divider(height: 1, color: AppColors.border),
                  const _ProfileCategorySkeleton(
                    titleWidth: 148,
                    subtitleWidth: 194,
                  ),
                  Divider(height: 1, color: AppColors.border),
                  const _ProfileCategorySkeleton(
                    titleWidth: 76,
                    subtitleWidth: 144,
                  ),
                  Divider(height: 1, color: AppColors.border),
                  const _ProfileCategorySkeleton(
                    titleWidth: 116,
                    subtitleWidth: 178,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const _ProfileSettingsSkeleton(),
            const SizedBox(height: 8),
            const SizedBox(
              height: 48,
              child: Center(
                child: CoordinatorSkeletonBlock(width: 92, height: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileCategorySkeleton extends StatelessWidget {
  final double titleWidth;
  final double subtitleWidth;

  const _ProfileCategorySkeleton({
    required this.titleWidth,
    required this.subtitleWidth,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 62,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            const CoordinatorSkeletonBlock(width: 30, height: 30, radius: 9),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CoordinatorSkeletonBlock(width: titleWidth, height: 14),
                  const SizedBox(height: 5),
                  CoordinatorSkeletonBlock(width: subtitleWidth, height: 11),
                ],
              ),
            ),
            const SizedBox(width: 24, height: 24),
          ],
        ),
      ),
    );
  }
}

class _ProfileSettingsSkeleton extends StatelessWidget {
  const _ProfileSettingsSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        children: [
          const Row(
            children: [
              CoordinatorSkeletonBlock(width: 34, height: 34, radius: 10),
              SizedBox(width: 10),
              CoordinatorSkeletonBlock(width: 76, height: 17),
            ],
          ),
          Divider(height: 22, color: colors.outlineVariant),
          const Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CoordinatorSkeletonBlock(width: 128, height: 14),
                    SizedBox(height: 5),
                    CoordinatorSkeletonBlock(width: 188, height: 11),
                    SizedBox(height: 4),
                    CoordinatorSkeletonBlock(width: 164, height: 11),
                  ],
                ),
              ),
              SizedBox(width: 8),
              CoordinatorSkeletonBlock(width: 48, height: 28, radius: 16),
            ],
          ),
        ],
      ),
    );
  }
}

class CoordinatorProfileStatsLoadingSkeleton extends StatelessWidget {
  const CoordinatorProfileStatsLoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: CoordinatorShimmer(
        child: Row(
          children: [
            for (var index = 0; index < 3; index++) ...[
              if (index > 0) ...[
                const SizedBox(width: 10),
                Container(width: 1, height: 34, color: Colors.white),
                const SizedBox(width: 10),
              ],
              const Expanded(
                child: Column(
                  children: [
                    CoordinatorSkeletonBlock(width: 34, height: 18),
                    SizedBox(height: 7),
                    CoordinatorSkeletonBlock(width: 70, height: 10),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class CoordinatorProfileSectionsLoadingSkeleton extends StatelessWidget {
  const CoordinatorProfileSectionsLoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: List.generate(
        3,
        (index) => Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: CoordinatorShimmer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CoordinatorSkeletonBlock(
                      width: 34,
                      height: 34,
                      radius: 10,
                    ),
                    const SizedBox(width: 10),
                    CoordinatorSkeletonBlock(
                      width: index == 0 ? 148 : 116,
                      height: 14,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const CoordinatorSkeletonBlock(
                  width: double.infinity,
                  height: 12,
                ),
                const SizedBox(height: 12),
                CoordinatorSkeletonBlock(
                  width: index == 1 ? 184 : 232,
                  height: 12,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
