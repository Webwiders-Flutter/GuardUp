import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '/core/constants/app_durations.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/features/company/company.dart';
import '/shared/widgets/misc/skeleton_effect.dart';
import '/shared/widgets/sections/app_image.dart';
import '../../bloc/featured_promotions/featured_promotions_bloc.dart';
import '../../data/models/promotion.model.dart';
import 'promo_banner.widget.dart';

/// The ad slider of [FeaturedPromotionsBloc].
///
/// Takes no space when there is nothing to show (no running ads, or the first
/// load failed): ads are optional content on the page.
class PromoSlider extends StatelessWidget {
  const PromoSlider({super.key, this.padding = EdgeInsets.zero});

  /// Applied only while something is shown.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FeaturedPromotionsBloc, FeaturedPromotionsState>(
      builder: (context, state) {
        if (state.isFirstLoad) {
          return Padding(padding: padding, child: const _SliderSkeleton());
        }
        final promotions = state.promotions;
        if (promotions.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: padding,
          // A new set of ads starts again from the first page.
          child: _SliderPages(
            key: ValueKey(promotions.map((p) => p.id).join()),
            promotions: promotions,
          ),
        );
      },
    );
  }
}

class _SliderPages extends StatefulWidget {
  const _SliderPages({super.key, required this.promotions});

  final List<PromotionModel> promotions;

  @override
  State<_SliderPages> createState() => _SliderPagesState();
}

class _SliderPagesState extends State<_SliderPages> {
  final _controller = PageController();
  final _page = ValueNotifier<int>(0);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startAutoSlide();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    _page.dispose();
    super.dispose();
  }

  void _startAutoSlide() {
    _timer?.cancel();
    if (widget.promotions.length < 2) return;
    _timer = Timer.periodic(AppDurations.autoSlide, (_) {
      if (!_controller.hasClients) return;
      final next = (_page.value + 1) % widget.promotions.length;
      _controller.animateToPage(
        next,
        duration: AppDurations.slow,
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: AppSizes.promoBanner,
          // Holds the slide while the user is touching it.
          child: Listener(
            onPointerDown: (_) => _timer?.cancel(),
            onPointerUp: (_) => _startAutoSlide(),
            onPointerCancel: (_) => _startAutoSlide(),
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.promotions.length,
              onPageChanged: (index) => _page.value = index,
              itemBuilder: (context, index) {
                final promotion = widget.promotions[index];
                final company = promotion.company;
                // The banner has a fixed height, so very large system
                // fonts are capped instead of overflowing it.
                return MediaQuery.withClampedTextScaling(
                  maxScaleFactor: AppSizes.promoBannerMaxTextScale,
                  child: PromoBanner(
                    image: promotion.bannerUrl == null
                        ? null
                        : AppImage.network(
                            imageUrl: promotion.bannerUrl!,
                            width: double.infinity,
                            height: double.infinity,
                          ),
                    title: promotion.title,
                    description: promotion.description,
                    companyName: company?.displayName,
                    onBookNow: company == null
                        ? null
                        : () => context.push(
                            CompanyDetailsScreen.route,
                            extra: company,
                          ),
                  ),
                );
              },
            ),
          ),
        ),
        if (widget.promotions.length > 1) ...[
          AppSpacing.sm.h,
          ValueListenableBuilder<int>(
            valueListenable: _page,
            builder: (context, page, _) =>
                _Dots(count: widget.promotions.length, active: page),
          ),
        ],
      ],
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.active});

  final int count;
  final int active;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: AppDurations.normal,
            margin: AppSpacing.xxs.xPadding,
            width: i == active ? AppSizes.pageDotActive : AppSizes.pageDot,
            height: AppSizes.pageDot,
            decoration: BoxDecoration(
              color: i == active
                  ? context.colors.primary
                  : context.colors.outlineVariant,
              borderRadius: AppRadius.full.toBorderRadius,
            ),
          ),
      ],
    );
  }
}

class _SliderSkeleton extends StatelessWidget {
  const _SliderSkeleton();

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      effect: SkeletonEffect.shimmer(
        baseColor: context.colors.surfaceContainer,
        highlightColor: context.colors.surfaceContainerHigh,
      ),
      child: Skeleton.leaf(
        child: QuickContainer(
          w: double.infinity,
          h: AppSizes.promoBanner,
          color: context.colors.surfaceContainer,
          borderRadius: AppRadius.lg.toBorderRadius,
        ),
      ),
    );
  }
}
