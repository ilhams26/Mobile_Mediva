import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../config/api_config.dart';
import '../config/app_theme.dart';
import '../models/medicine.dart';
import '../utils/currency_formatter.dart';
import 'shimmer_skeleton.dart';

/// Carousel horizontal "Rekomendasi Untukmu" yang bergulir otomatis secara halus
/// dari kiri ke kanan, berhenti otomatis saat disentuh/digeser pengguna, dan
/// menghormati pengaturan reduced-motion sistem.
class AutoScrollRecommendations extends StatefulWidget {
  const AutoScrollRecommendations({
    super.key,
    required this.items,
    required this.onTapMedicine,
  });

  final List<Medicine> items;
  final void Function(Medicine obat) onTapMedicine;

  @override
  State<AutoScrollRecommendations> createState() =>
      _AutoScrollRecommendationsState();
}

class _AutoScrollRecommendationsState extends State<AutoScrollRecommendations> {
  static const double _cardWidth = 152.0;
  static const double _cardGap = 12.0;
  static const double _itemExtent = _cardWidth + _cardGap;
  static const int _loopMultiplier = 1000;

  late ScrollController _scrollController;
  Timer? _autoScrollTimer;
  Timer? _resumeTimer;
  bool _isUserInteracting = false;

  double _initialOffsetFor(int count) {
    if (count <= 0) return 0;
    return count * (_loopMultiplier ~/ 2) * _itemExtent;
  }

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController(
      initialScrollOffset: _initialOffsetFor(widget.items.length),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _startAutoScroll();
      }
    });
  }

  @override
  void didUpdateWidget(covariant AutoScrollRecommendations oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      _stopAutoScroll();
      if (_scrollController.hasClients && widget.items.isNotEmpty) {
        _scrollController.jumpTo(_initialOffsetFor(widget.items.length));
      }
      _startAutoScroll();
    }
  }

  void _startAutoScroll() {
    _autoScrollTimer?.cancel();
    if (!mounted || widget.items.length <= 1) return;
    if (MediaQuery.disableAnimationsOf(context)) return;

    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 30), (_) {
      if (!mounted || _isUserInteracting || !_scrollController.hasClients) {
        return;
      }
      final position = _scrollController.position;
      final nextOffset = position.pixels + 0.95;

      // Reset halus ke tengah jika mendekati batas akhir daftar virtual
      if (nextOffset >= position.maxScrollExtent - (_itemExtent * 10)) {
        _scrollController.jumpTo(_initialOffsetFor(widget.items.length));
      } else {
        _scrollController.jumpTo(nextOffset);
      }
    });
  }

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
  }

  void _pauseForInteraction() {
    _resumeTimer?.cancel();
    _isUserInteracting = true;
  }

  void _scheduleResume() {
    _resumeTimer?.cancel();
    _resumeTimer = Timer(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      _isUserInteracting = false;
    });
  }

  @override
  void dispose() {
    _stopAutoScroll();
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

    final bool enableLoop = items.length > 1;
    final int totalCount = enableLoop ? items.length * _loopMultiplier : items.length;

    return Listener(
      onPointerDown: (_) => _pauseForInteraction(),
      onPointerUp: (_) => _scheduleResume(),
      onPointerCancel: (_) => _scheduleResume(),
      child: ListView.builder(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        // reverse: true membuat penambahan scroll offset menggulirkan kartu
        // secara visual dari KIRI ke KANAN.
        reverse: enableLoop,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        itemCount: totalCount,
        itemBuilder: (context, index) {
          final obat = items[index % items.length];
          final imageUrl = obat.fotoUrl;

          return Padding(
            padding: const EdgeInsets.only(right: _cardGap),
            child: SizedBox(
              width: _cardWidth,
              child: Material(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                elevation: 0,
                child: InkWell(
                  onTap: () => widget.onTapMedicine(obat),
                  borderRadius: BorderRadius.circular(16),
                  child: Ink(
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: colorScheme.primary.withValues(
                          alpha: isDark ? 0.28 : 0.16,
                        ),
                        width: 1.1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (isDark ? Colors.black : AppColors.primary)
                              .withValues(alpha: isDark ? 0.28 : 0.08),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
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
                              Container(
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
                                            size: 36,
                                            color: colorScheme.primary
                                                .withValues(alpha: 0.45),
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Icon(
                                          Icons.medication_rounded,
                                          size: 36,
                                          color: colorScheme.primary
                                              .withValues(alpha: 0.45),
                                        ),
                                      ),
                              ),
                              Positioned(
                                top: 8,
                                left: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (obat.isObatKeras
                                            ? const Color(0xFFE65100)
                                            : AppColors.primary)
                                        .withValues(alpha: 0.90),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        obat.isObatKeras
                                            ? Icons.medical_information_rounded
                                            : Icons.auto_awesome_rounded,
                                        size: 10,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        obat.isObatKeras ? 'Resep' : 'Pilihan',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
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
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Rp ${formatRupiah(obat.harga)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: colorScheme.primary,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: obat.stokTotal > 0
                                          ? AppColors.success
                                          : AppColors.danger,
                                    ),
                                  ),
                                ],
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
