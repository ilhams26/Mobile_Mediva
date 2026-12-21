import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../config/api_config.dart';
import '../config/app_theme.dart';
import '../models/medicine.dart';
import '../utils/currency_formatter.dart';
import 'shimmer_skeleton.dart';

/// Carousel horizontal "Rekomendasi Untukmu" yang bergeser halus 1 kartu ke kiri
/// setiap 3 detik (hemat CPU/GPU di Chrome & Mobile), dapat di-drag bebas
/// menggunakan sentuhan maupun mouse, serta otomatis berhenti saat disentuh.
class AutoScrollRecommendations extends StatefulWidget {
  const AutoScrollRecommendations({
    super.key,
    required this.items,
    required this.onTapMedicine,
  });

  final List<Medicine> items;
  final void Function(Medicine obat, String heroTag) onTapMedicine;

  @override
  State<AutoScrollRecommendations> createState() =>
      _AutoScrollRecommendationsState();
}

class _AutoScrollRecommendationsState extends State<AutoScrollRecommendations> {
  static const double _cardWidth = 148.0;
  static const double _cardGap = 12.0;
  static const double _itemExtent = _cardWidth + _cardGap;
  static const Duration _stepInterval = Duration(seconds: 3);
  static const Duration _slideDuration = Duration(milliseconds: 520);

  late final ScrollController _scrollController;
  Timer? _stepTimer;
  Timer? _resumeTimer;
  bool _isUserInteracting = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _startSteppedCarousel();
      }
    });
  }

  @override
  void didUpdateWidget(covariant AutoScrollRecommendations oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      _stopCarousel();
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
      _startSteppedCarousel();
    }
  }

  void _startSteppedCarousel() {
    _stepTimer?.cancel();
    if (!mounted || widget.items.length <= 1) return;
    if (MediaQuery.disableAnimationsOf(context)) return;

    _stepTimer = Timer.periodic(_stepInterval, (_) {
      if (!mounted || _isUserInteracting || !_scrollController.hasClients) {
        return;
      }

      final position = _scrollController.position;
      if (position.maxScrollExtent <= 0) return;

      final double nextOffset = position.pixels + _itemExtent;
      if (position.pixels >= position.maxScrollExtent - 8) {
        // Kembali halus ke awal saat mencapai item terakhir
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeOutCubic,
        );
      } else {
        _scrollController.animateTo(
          nextOffset.clamp(0.0, position.maxScrollExtent),
          duration: _slideDuration,
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _stopCarousel() {
    _stepTimer?.cancel();
    _stepTimer = null;
  }

  void _pauseForInteraction() {
    _resumeTimer?.cancel();
    _isUserInteracting = true;
  }

  void _scheduleResume() {
    _resumeTimer?.cancel();
    _resumeTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      _isUserInteracting = false;
    });
  }

  @override
  void dispose() {
    _stopCarousel();
    _resumeTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final items = widget.items;

    if (items.isEmpty) {
      return const Center(
        child: Text(
          'Belum ada rekomendasi obat.',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    return Listener(
      onPointerDown: (_) => _pauseForInteraction(),
      onPointerUp: (_) => _scheduleResume(),
      onPointerCancel: (_) => _scheduleResume(),
      child: ListView.builder(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final obat = items[index];
          final imageUrl = obat.fotoUrl;
          final heroTag = 'obat-rec-${obat.id}-$index';

          return Padding(
            padding: const EdgeInsets.only(right: _cardGap),
            child: SizedBox(
              width: _cardWidth,
              child: Material(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                elevation: 0,
                child: InkWell(
                  onTap: () => widget.onTapMedicine(obat, heroTag),
                  borderRadius: BorderRadius.circular(14),
                  child: Ink(
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: colorScheme.primary.withValues(
                          alpha: isDark ? 0.28 : 0.20,
                        ),
                        width: 1.1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (isDark ? Colors.black : AppColors.primary)
                              .withValues(alpha: isDark ? 0.24 : 0.07),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Hero(
                                tag: heroTag,
                                child: Container(
                                  color: isDark
                                      ? const Color(0xFF252A33)
                                      : const Color(0xFFF3F8FF),
                                  child: imageUrl != null
                                      ? Image.network(
                                          imageUrl,
                                          headers: ApiConfig.imageHeaders,
                                          width: double.infinity,
                                          fit: BoxFit.cover,
                                          loadingBuilder: (
                                            context,
                                            child,
                                            loadingProgress,
                                          ) {
                                            if (loadingProgress == null) {
                                              return child;
                                            }
                                            return const ImageShimmerBox();
                                          },
                                          errorBuilder: (_, __, ___) => Center(
                                            child: Icon(
                                              Icons.medication_rounded,
                                              size: 34,
                                              color: colorScheme.primary
                                                  .withValues(alpha: 0.45),
                                            ),
                                          ),
                                        )
                                      : Center(
                                          child: Icon(
                                            Icons.medication_rounded,
                                            size: 34,
                                            color: colorScheme.primary
                                                .withValues(alpha: 0.45),
                                          ),
                                        ),
                                ),
                              ),
                              if (obat.isObatKeras)
                                Positioned(
                                  top: 8,
                                  left: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF3A1818)
                                          : const Color(0xFFFFEBEE),
                                      borderRadius: BorderRadius.circular(7),
                                      border: Border.all(
                                        color:
                                            Colors.red.withValues(alpha: 0.45),
                                      ),
                                    ),
                                    child: const Text(
                                      'K',
                                      style: TextStyle(
                                        color: Colors.red,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                obat.nama,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Rp ${formatRupiah(obat.harga)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
