import 'package:material_ui/material_ui.dart';

/// Efek kilau (shimmer) ringan tanpa dependensi eksternal, adaptif terhadap tema terang & gelap.
class ShimmerEffect extends StatefulWidget {
  final Widget child;
  final Duration duration;

  const ShimmerEffect({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1350),
  });

  @override
  State<ShimmerEffect> createState() => _ShimmerEffectState();
}

class _ShimmerEffectState extends State<ShimmerEffect>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..repeat();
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
        ? const Color(0xFF282D35)
        : const Color(0xFFDCE7F5);
    final highlightColor = isDark
        ? const Color(0xFF3E4756)
        : const Color(0xFFF6FAFF);

    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final slide = (_controller.value * 3.0) - 1.5;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(-1.0 + slide, -0.3),
              end: Alignment(1.0 + slide, 0.3),
              colors: [baseColor, highlightColor, baseColor],
              stops: const [0.15, 0.5, 0.85],
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}

/// Balok/lingkaran dasar untuk menyusun skeleton UI.
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double? height;
  final double borderRadius;
  final BoxShape shape;
  final EdgeInsetsGeometry? margin;

  const SkeletonBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 8,
    this.shape = BoxShape.rectangle,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: width,
      height: height,
      margin: margin,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2C323B) : const Color(0xFFE3ECF7),
        shape: shape,
        borderRadius:
            shape == BoxShape.circle ? null : BorderRadius.circular(borderRadius),
      ),
    );
  }
}

/// Placeholder shimmer untuk gambar jaringan saat sedang dimuat.
class ImageShimmerBox extends StatelessWidget {
  final double? width;
  final double? height;
  final double borderRadius;
  final BoxShape shape;

  const ImageShimmerBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 0,
    this.shape = BoxShape.rectangle,
  });

  @override
  Widget build(BuildContext context) {
    return ShimmerEffect(
      child: SkeletonBox(
        width: width ?? double.infinity,
        height: height ?? double.infinity,
        borderRadius: borderRadius,
        shape: shape,
      ),
    );
  }
}

/// Skeleton judul sapaan di Beranda.
class HomeGreetingSkeleton extends StatelessWidget {
  const HomeGreetingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const ShimmerEffect(
      child: SkeletonBox(width: 170, height: 26, borderRadius: 8),
    );
  }
}

/// Skeleton kartu horizontal untuk bagian "Rekomendasi Untukmu".
class HomeRecommendationSkeleton extends StatelessWidget {
  const HomeRecommendationSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ShimmerEffect(
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 4,
        itemBuilder: (context, index) {
          return Container(
            width: 140,
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.18),
              ),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SkeletonBox(
                    width: double.infinity,
                    borderRadius: 11,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 96, height: 13, borderRadius: 6),
                      SizedBox(height: 6),
                      SkeletonBox(width: 68, height: 11, borderRadius: 6),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Skeleton chip horizontal untuk bagian "Kategori".
class HomeCategorySkeleton extends StatelessWidget {
  const HomeCategorySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    const widths = [68.0, 96.0, 82.0, 108.0, 88.0];
    return ShimmerEffect(
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: widths.length,
        itemBuilder: (context, index) {
          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: SkeletonBox(
              width: widths[index],
              height: 36,
              borderRadius: 20,
            ),
          );
        },
      ),
    );
  }
}

/// Skeleton grid 2 kolom untuk "Katalog Obat".
class HomeCatalogGridSkeleton extends StatelessWidget {
  final int itemCount;

  const HomeCatalogGridSkeleton({super.key, this.itemCount = 6});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ShimmerEffect(
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        itemCount: itemCount,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.65,
        ),
        itemBuilder: (context, index) {
          return Container(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.2),
              ),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SkeletonBox(
                    width: double.infinity,
                    borderRadius: 11,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 115, height: 14, borderRadius: 6),
                      SizedBox(height: 6),
                      SkeletonBox(width: 78, height: 13, borderRadius: 6),
                      SizedBox(height: 10),
                      SkeletonBox(
                        width: double.infinity,
                        height: 36,
                        borderRadius: 8,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Skeleton daftar pesanan untuk tab Sedang Diproses & Riwayat.
class OrderListSkeleton extends StatelessWidget {
  final int itemCount;

  const OrderListSkeleton({super.key, this.itemCount = 4});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ShimmerEffect(
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          return Card(
            color: colorScheme.surface,
            elevation: 1,
            margin: const EdgeInsets.only(bottom: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: colorScheme.outline.withValues(alpha: 0.18),
              ),
            ),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SkeletonBox(width: 130, height: 15, borderRadius: 6),
                      SkeletonBox(width: 86, height: 24, borderRadius: 20),
                    ],
                  ),
                  SizedBox(height: 14),
                  SkeletonBox(width: double.infinity, height: 1, borderRadius: 1),
                  SizedBox(height: 14),
                  SkeletonBox(width: 210, height: 14, borderRadius: 6),
                  SizedBox(height: 8),
                  SkeletonBox(width: 150, height: 12, borderRadius: 6),
                  SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SkeletonBox(width: 90, height: 13, borderRadius: 6),
                      SkeletonBox(width: 84, height: 15, borderRadius: 6),
                    ],
                  ),
                  SizedBox(height: 12),
                  SkeletonBox(
                    width: double.infinity,
                    height: 36,
                    borderRadius: 8,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Skeleton daftar notifikasi.
class NotificationListSkeleton extends StatelessWidget {
  final int itemCount;

  const NotificationListSkeleton({super.key, this.itemCount = 6});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ShimmerEffect(
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          return Card(
            elevation: 0,
            color: colorScheme.surface,
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: colorScheme.outline.withValues(alpha: 0.16),
              ),
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 42, height: 42, shape: BoxShape.circle),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 150, height: 14, borderRadius: 6),
                        SizedBox(height: 8),
                        SkeletonBox(
                          width: double.infinity,
                          height: 12,
                          borderRadius: 6,
                        ),
                        SizedBox(height: 6),
                        SkeletonBox(width: 180, height: 12, borderRadius: 6),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Skeleton halaman Profil Saya.
class ProfileSkeleton extends StatelessWidget {
  const ProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ShimmerEffect(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              color: colorScheme.surface,
              child: const Column(
                children: [
                  SkeletonBox(width: 100, height: 100, shape: BoxShape.circle),
                  SizedBox(height: 16),
                  SkeletonBox(width: 130, height: 22, borderRadius: 8),
                  SizedBox(height: 8),
                  SkeletonBox(width: 150, height: 14, borderRadius: 6),
                ],
              ),
            ),
            const SizedBox(height: 15),
            Container(
              color: colorScheme.surface,
              child: Column(
                children: List.generate(
                  5,
                  (index) => Column(
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        child: Row(
                          children: [
                            SkeletonBox(
                              width: 24,
                              height: 24,
                              shape: BoxShape.circle,
                            ),
                            SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SkeletonBox(
                                    width: 140,
                                    height: 14,
                                    borderRadius: 6,
                                  ),
                                  SizedBox(height: 6),
                                  SkeletonBox(
                                    width: 190,
                                    height: 11,
                                    borderRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                            SkeletonBox(width: 16, height: 16, borderRadius: 4),
                          ],
                        ),
                      ),
                      if (index < 4) const Divider(height: 1),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton item keranjang saat memuat data keranjang.
class CartListSkeleton extends StatelessWidget {
  final int itemCount;

  const CartListSkeleton({super.key, this.itemCount = 4});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ShimmerEffect(
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          return Card(
            color: colorScheme.surface,
            elevation: 1,
            margin: const EdgeInsets.only(bottom: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: colorScheme.outline.withValues(alpha: 0.16),
              ),
            ),
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Row(
                children: [
                  SkeletonBox(width: 60, height: 60, borderRadius: 8),
                  SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 135, height: 15, borderRadius: 6),
                        SizedBox(height: 8),
                        SkeletonBox(width: 85, height: 13, borderRadius: 6),
                      ],
                    ),
                  ),
                  SkeletonBox(width: 86, height: 28, borderRadius: 14),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Skeleton dropdown kecil (contoh: saat memuat daftar resep di modal checkout).
class DropdownFieldSkeleton extends StatelessWidget {
  const DropdownFieldSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 6),
      child: ShimmerEffect(
        child: SkeletonBox(
          width: double.infinity,
          height: 52,
          borderRadius: 10,
        ),
      ),
    );
  }
}

/// Overlay kilau shimmer diagonal halus untuk mempercantik kartu Katalog Obat
/// tanpa menutupi teks atau tombol interaktif, serta menghormati reduced-motion.
class CatalogCardShimmerOverlay extends StatefulWidget {
  const CatalogCardShimmerOverlay({
    super.key,
    required this.child,
    this.phaseOffset = 0.0,
    this.duration = const Duration(milliseconds: 3400),
  });

  final Widget child;
  final double phaseOffset;
  final Duration duration;

  @override
  State<CatalogCardShimmerOverlay> createState() =>
      _CatalogCardShimmerOverlayState();
}

class _CatalogCardShimmerOverlayState extends State<CatalogCardShimmerOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheenColor = isDark
        ? const Color(0xFF90CAF9).withValues(alpha: 0.14)
        : Colors.white.withValues(alpha: 0.42);

    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                // Fase berstagger antar kartu; kilau menyapu 45% siklus lalu jeda tenang
                final double t =
                    (_controller.value + widget.phaseOffset) % 1.0;
                if (t > 0.46) {
                  return const SizedBox.shrink();
                }
                final double progress = t / 0.46;
                final double slide = -1.6 + progress * 3.2;

                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(slide - 0.55, -1.0),
                      end: Alignment(slide + 0.55, 1.0),
                      colors: [
                        Colors.transparent,
                        sheenColor,
                        Colors.transparent,
                      ],
                      stops: const [0.15, 0.5, 0.85],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
