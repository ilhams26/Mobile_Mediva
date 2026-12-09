import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_theme.dart';
import '../widgets/mediva_robot_2d.dart';
import 'login_screen.dart';
import 'register_screen.dart';

/// Helper penyimpanan status onboarding di SharedPreferences.
class OnboardingStorage {
  OnboardingStorage._();

  static const String _key = 'mediva_has_seen_onboarding';

  static Future<bool> hasSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key) ?? false;
  }

  static Future<void> markSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }
}

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.badge,
    required this.badgeIcon,
    required this.title,
    required this.description,
    required this.accentColor,
  });

  final String badge;
  final IconData badgeIcon;
  final String title;
  final String description;
  final Color accentColor;
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  static const List<_OnboardingSlideData> _slides = [
    _OnboardingSlideData(
      badge: 'ASISTEN AI 24/7',
      badgeIcon: Icons.auto_awesome_rounded,
      title: 'Tanya Obat Lebih Cepat Bersama Mediva AI',
      description:
          'Robot asisten Mediva siap membantu menjawab keluhan ringan, info obat, dan rekomendasi tepat kapan saja.',
      accentColor: AppColors.primary,
    ),
    _OnboardingSlideData(
      badge: 'RESEP TERVERIFIKASI',
      badgeIcon: Icons.verified_user_rounded,
      title: 'Unggah Resep Dokter Langsung dari Ponsel',
      description:
          'Foto resep dokter Anda tanpa antre. Tim apotek Mediva memvalidasi resep dengan cepat, aman, dan akurat.',
      accentColor: Color(0xFF0288D1),
    ),
    _OnboardingSlideData(
      badge: 'APOTEK MODERN',
      badgeIcon: Icons.local_pharmacy_rounded,
      title: 'Pesan Obat Asli & Pantau Status Real-Time',
      description:
          'Belanja obat terjamin kualitasnya, bayar dengan mudah, dan pantau progres pesanan langsung dari genggaman.',
      accentColor: AppColors.success,
    ),
  ];

  late final PageController _pageController;
  late final AnimationController _ambientController;

  double _pageOffset = 0.0;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController()..addListener(_handlePageScroll);
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  void _handlePageScroll() {
    if (!_pageController.hasClients) return;
    final double page = _pageController.page ?? _currentPage.toDouble();
    if ((page - _pageOffset).abs() > 0.0005) {
      setState(() {
        _pageOffset = page.clamp(0.0, (_slides.length - 1).toDouble());
      });
    }
  }

  @override
  void dispose() {
    _pageController.removeListener(_handlePageScroll);
    _pageController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  bool get _isLastPage => _currentPage == _slides.length - 1;

  void _goToPage(int index) {
    if (!_pageController.hasClients) return;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (reducedMotion) {
      _pageController.jumpToPage(index);
      return;
    }
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
    );
  }

  void _handleNext() {
    if (_isLastPage) {
      _completeOnboarding(goToRegister: false);
    } else {
      _goToPage(_currentPage + 1);
    }
  }

  Future<void> _completeOnboarding({bool goToRegister = false}) async {
    await OnboardingStorage.markSeen();
    if (!mounted) return;

    final Widget targetScreen =
        goToRegister ? const RegisterScreen() : const LoginScreen();

    Navigator.pushReplacement(
      context,
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 420),
        pageBuilder: (_, __, ___) => targetScreen,
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  Color _currentAccentColor() {
    final int lower = _pageOffset.floor().clamp(0, _slides.length - 1);
    final int upper = _pageOffset.ceil().clamp(0, _slides.length - 1);
    final double t = _pageOffset - lower;
    return Color.lerp(_slides[lower].accentColor, _slides[upper].accentColor, t) ??
        AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool reducedMotion = MediaQuery.disableAnimationsOf(context);
    final Color activeAccent = _currentAccentColor();

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkScaffold : AppColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final double height = constraints.maxHeight;
          final double width = constraints.maxWidth;
          final bool isCompact = height < 680;
          final double robotSize = math
              .min(width * 0.78, height * (isCompact ? 0.34 : 0.39))
              .clamp(175.0, 300.0);

          return Stack(
            children: [
              // 1. Latar gradien adaptif tema Mediva + aura 2D parallax lembut
              Positioned.fill(
                child: _buildAnimatedBackground(
                  isDark: isDark,
                  activeAccent: activeAccent,
                  width: width,
                  height: height,
                ),
              ),

              // 2. Konten utama dengan SafeArea
              SafeArea(
                child: Column(
                  children: [
                    // Header: Logo Mediva resmi + tombol Lewati
                    _buildTopBar(isDark: isDark),

                    // Area interaktif penuh: Hero 2D Robot + Kartu Bawah + PageView 1:1 finger-tracking
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, bodyBox) {
                          final double bodyHeight = bodyBox.maxHeight;
                          final double heroRatio = isCompact ? 0.42 : 0.47;
                          final double heroHeight = bodyHeight * heroRatio;
                          final double controlsReserve =
                              (isCompact ? 128.0 : 144.0) +
                              (_isLastPage ? 44.0 : 0.0);

                          return Stack(
                            children: [
                              // Layer Visual (Robot 2D di atas + Kartu Bawah dengan indikator & tombol)
                              Column(
                                children: [
                                  SizedBox(
                                    height: heroHeight,
                                    child: Center(
                                      child: AnimatedBuilder(
                                        animation: _ambientController,
                                        builder: (context, _) {
                                          return MedivaRobot2D(
                                            pageOffset: _pageOffset,
                                            animationValue:
                                                _ambientController.value,
                                            size: math.min(
                                              robotSize,
                                              heroHeight * 0.94,
                                            ),
                                            reducedMotion: reducedMotion,
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: _buildBottomCardShell(
                                      isDark: isDark,
                                      isCompact: isCompact,
                                      activeAccent: activeAccent,
                                    ),
                                  ),
                                ],
                              ),

                              // Layer PageView penuh di atas Hero & area teks kartu
                              // (swipe 60fps 1:1 di mana saja tanpa menutupi indikator & tombol)
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                bottom: controlsReserve,
                                child: PageView.builder(
                                  controller: _pageController,
                                  itemCount: _slides.length,
                                  onPageChanged: (index) {
                                    setState(() => _currentPage = index);
                                  },
                                  itemBuilder: (context, index) {
                                    return Column(
                                      children: [
                                        // Zona atas transparan tepat selaras dengan Hero Robot
                                        SizedBox(height: heroHeight),
                                        // Zona teks selaras sempurna di ruang atas kartu putih
                                        Expanded(
                                          child: Padding(
                                            padding: EdgeInsets.fromLTRB(
                                              36,
                                              isCompact ? 16 : 22,
                                              36,
                                              4,
                                            ),
                                            child: _buildSlideCopy(
                                              slide: _slides[index],
                                              index: index,
                                              isDark: isDark,
                                              isCompact: isCompact,
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAnimatedBackground({
    required bool isDark,
    required Color activeAccent,
    required double width,
    required double height,
  }) {
    final double normalizedOffset = _pageOffset / (_slides.length - 1);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [
                  Color(0xFF0A1629),
                  Color(0xFF10223E),
                  AppColors.darkScaffold,
                ]
              : const [
                  Color(0xFFF6FBFF),
                  AppColors.background,
                  Color(0xFFD6EAFC),
                ],
        ),
      ),
      child: Stack(
        children: [
          // Blob aura 2D kiri-atas bergerak halus mengikuti geseran slide
          Positioned(
            top: -height * 0.08 + normalizedOffset * 28,
            left: -width * 0.18 + normalizedOffset * (width * 0.42),
            child: IgnorePointer(
              child: Container(
                width: width * 0.72,
                height: width * 0.72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      activeAccent.withValues(alpha: isDark ? 0.22 : 0.14),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Blob aura 2D kanan-tengah bergerak berlawanan (parallax depth 2D)
          Positioned(
            top: height * 0.22 - normalizedOffset * 24,
            right: -width * 0.20 + normalizedOffset * (width * 0.28),
            child: IgnorePointer(
              child: Container(
                width: width * 0.58,
                height: width * 0.58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF4DD0FF)
                          .withValues(alpha: isDark ? 0.14 : 0.16),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar({required bool isDark}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Logo resmi Mediva (kontras terjaga di mode terang & gelap)
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isDark ? 12 : 4,
              vertical: isDark ? 6 : 2,
            ),
            decoration: isDark
                ? BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(12),
                  )
                : null,
            child: Semantics(
              label: 'Logo Mediva',
              image: true,
              child: Image.asset(
                'assets/images/Logo_Mediva.png',
                height: 32,
                fit: BoxFit.contain,
              ),
            ),
          ),

          // Tombol Lewati (touch target >= 48dp, memudar halus di slide terakhir)
          AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            opacity: _isLastPage ? 0.0 : 1.0,
            child: IgnorePointer(
              ignoring: _isLastPage,
              child: TextButton(
                onPressed: () => _completeOnboarding(goToRegister: false),
                style: TextButton.styleFrom(
                  minimumSize: const Size(64, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  foregroundColor: isDark
                      ? const Color(0xFF90CAF9)
                      : AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Lewati',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomCardShell({
    required bool isDark,
    required bool isCompact,
    required Color activeAccent,
  }) {
    final Color cardColor = isDark ? AppColors.darkSurface : AppColors.white;
    final Color borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.primary.withValues(alpha: 0.10);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : AppColors.primary)
                .withValues(alpha: isDark ? 0.35 : 0.10),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          isCompact ? 18 : 24,
          24,
          isCompact ? 14 : 20,
        ),
        child: Column(
          children: [
            // Ruang kosong untuk layer PageView teks di atasnya
            const Spacer(),

            // Indikator Pill Dinamis (morph real-time saat swipe)
            _buildPageIndicators(
              isDark: isDark,
              activeAccent: activeAccent,
            ),

            SizedBox(height: isCompact ? 14 : 18),

            // Baris Aksi: Tombol Kembali + CTA Utama (Lanjut / Mulai Sekarang)
            Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  width: _currentPage > 0 ? 52 : 0,
                  margin: EdgeInsets.only(right: _currentPage > 0 ? 12 : 0),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: _currentPage > 0 ? 1.0 : 0.0,
                    child: _currentPage > 0
                        ? SizedBox(
                            width: 52,
                            height: 52,
                            child: OutlinedButton(
                              onPressed: () => _goToPage(_currentPage - 1),
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.zero,
                                side: BorderSide(
                                  color: isDark
                                      ? Colors.white24
                                      : AppColors.primary
                                          .withValues(alpha: 0.28),
                                  width: 1.5,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: Icon(
                                Icons.arrow_back_rounded,
                                semanticLabel: 'Slide sebelumnya',
                                color: isDark
                                    ? Colors.white
                                    : AppColors.primary,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),

                // Tombol Primary CTA (>= 52dp height)
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _handleNext,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shadowColor: AppColors.primary.withValues(alpha: 0.35),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 240),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: Row(
                          key: ValueKey<bool>(_isLastPage),
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                _isLastPage ? 'Mulai Sekarang' : 'Lanjut',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              _isLastPage
                                  ? Icons.rocket_launch_rounded
                                  : Icons.arrow_forward_rounded,
                              size: 19,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Tautan daftar cepat pada slide terakhir
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              child: _isLastPage
                  ? Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: TextButton(
                        onPressed: () =>
                            _completeOnboarding(goToRegister: true),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(120, 36),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text.rich(
                          TextSpan(
                            text: 'Pengguna baru? ',
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark
                                  ? Colors.white70
                                  : AppColors.textMuted,
                            ),
                            children: [
                              TextSpan(
                                text: 'Daftar Akun',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? const Color(0xFF64B5F6)
                                      : AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlideCopy({
    required _OnboardingSlideData slide,
    required int index,
    required bool isDark,
    required bool isCompact,
  }) {
    final double delta = (_pageOffset - index).clamp(-1.0, 1.0);
    final double opacity = (1.0 - delta.abs() * 0.85).clamp(0.0, 1.0);

    return Opacity(
      opacity: opacity,
      child: Transform.translate(
        offset: Offset(-delta * 18.0, delta.abs() * 8.0),
        child: Center(
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Pill kategori fitur
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: slide.accentColor
                        .withValues(alpha: isDark ? 0.18 : 0.11),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: slide.accentColor
                          .withValues(alpha: isDark ? 0.36 : 0.22),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        slide.badgeIcon,
                        size: 14,
                        color: isDark
                            ? const Color(0xFF64B5F6)
                            : slide.accentColor,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        slide.badge,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                          color: isDark
                              ? const Color(0xFF90CAF9)
                              : slide.accentColor,
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: isCompact ? 12 : 16),

                // Judul utama
                Text(
                  slide.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isCompact ? 20 : 22,
                    height: 1.26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: isDark
                        ? Colors.white
                        : const Color(0xFF0A2350),
                  ),
                ),

                SizedBox(height: isCompact ? 8 : 12),

                // Deskripsi singkat & mudah dibaca
                Text(
                  slide.description,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isCompact ? 13.5 : 14.5,
                    height: 1.52,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.76)
                        : const Color(0xFF475569),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPageIndicators({
    required bool isDark,
    required Color activeAccent,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_slides.length, (index) {
        final double selectedness =
            (1.0 - (_pageOffset - index).abs()).clamp(0.0, 1.0);
        final double pillWidth = 8.0 + selectedness * 22.0;
        final Color inactiveColor = isDark
            ? Colors.white.withValues(alpha: 0.22)
            : AppColors.primary.withValues(alpha: 0.18);
        final Color dotColor =
            Color.lerp(inactiveColor, activeAccent, selectedness) ??
                activeAccent;

        return Semantics(
          button: true,
          selected: _currentPage == index,
          label: 'Slide ${index + 1} dari ${_slides.length}',
          child: GestureDetector(
            onTap: () => _goToPage(index),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
              child: Container(
                width: pillWidth,
                height: 8,
                decoration: BoxDecoration(
                  color: dotColor,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
