import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../config/api_config.dart';
import '../config/app_theme.dart';
import '../models/medicine.dart';
import '../models/medicine_category.dart';
import '../services/ai_chat_service.dart';
import '../services/api_service.dart';
import '../services/cart_service.dart';
import '../utils/currency_formatter.dart';
import '../widgets/ai_chat_bottom_sheet.dart';
import '../widgets/auto_scroll_recommendations.dart';
import '../widgets/mediva_robot_2d.dart';
import '../widgets/shimmer_skeleton.dart';
import 'cart_screen.dart';
import 'notification_screen.dart';
import 'obat_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onOpenCart});

  final void Function({int? targetObatId, int? targetResepId})? onOpenCart;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Medicine> medicines = [];
  List<Medicine> recommendations = [];
  List<MedicineCategory> categories = [];
  bool _isInitialLoading = true;
  bool _isCatalogLoading = true;
  bool _hasLoadedProfile = false;
  int unreadNotifCount = 0;

  String? currentSearch;
  int? currentKategoriId;
  String namaUser = "Pengguna";

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _isSearchHovered = false;
  bool _isSearchFocused = false;
  Timer? _searchDebounce;

  String _timeGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat Pagi';
    if (hour < 15) return 'Selamat Siang';
    if (hour < 18) return 'Selamat Sore';
    return 'Selamat Malam';
  }

  void _showChatSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AiChatBottomSheet(),
    );
  }

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(_onSearchFocusChanged);
    _fetchData();
  }

  void _onSearchFocusChanged() {
    if (!mounted) return;
    setState(() {
      _isSearchFocused = _searchFocusNode.hasFocus;
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchFocusNode.removeListener(_onSearchFocusChanged);
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    setState(() {
      currentSearch = value;
    });
    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      _fetchCatalogOnly();
    });
  }

  Future<void> _fetchCatalogOnly() async {
    if (!mounted) return;
    setState(() => _isCatalogLoading = true);
    final data = await ApiService.getMedicines(
      search: currentSearch,
      kategoriId: currentKategoriId,
    );
    if (!mounted) return;
    setState(() {
      medicines = data;
      _isCatalogLoading = false;
    });
  }

  Future<void> _fetchData({bool reloadCategories = true}) async {
    setState(() {
      _isCatalogLoading = true;
      if (reloadCategories) {
        _isInitialLoading = true;
      }
    });
    final unreadCount = await ApiService.getUnreadNotificationCount();
    final profileData = await ApiService.getProfile();
    final categoryData = (reloadCategories || categories.isEmpty)
        ? await ApiService.getCategories()
        : categories;
    final recommendationData = (reloadCategories || recommendations.isEmpty)
        ? await ApiService.getRecommendations(limit: 10)
        : recommendations;
    final data = await ApiService.getMedicines(
      search: currentSearch,
      kategoriId: currentKategoriId,
    );

    if (!mounted) return;
    setState(() {
      if (profileData != null) {
        namaUser = profileData.username;
        _hasLoadedProfile = true;
      }
      categories = categoryData;
      recommendations = recommendationData;
      medicines = data;
      unreadNotifCount = unreadCount;
      _isInitialLoading = false;
      _isCatalogLoading = false;
    });
  }

  Future<void> _handleAddToCart(Medicine obat) async {
    if (obat.stokTotal <= 0) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Stok ${obat.nama} sedang habis.'),
          backgroundColor: Colors.orange.shade800,
        ),
      );
      return;
    }

    if (obat.isObatKeras) {
      try {
        await CartService.addToCart(obat);
        if (!mounted) return;
        final messenger = ScaffoldMessenger.of(context);
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '${obat.nama} masuk keranjang dalam kondisi terkunci. Unggah resep agar divalidasi staf.',
            ),
            backgroundColor: Colors.orange.shade800,
            duration: const Duration(seconds: 3),
            action: SnackBarAction(
              label: 'Keranjang',
              textColor: Colors.white,
              onPressed: () {
                if (widget.onOpenCart != null) {
                  widget.onOpenCart!(targetObatId: obat.id);
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CartScreen(targetObatId: obat.id),
                    ),
                  );
                }
              },
            ),
          ),
        );
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal masuk keranjang, coba lagi.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    try {
      await CartService.addToCart(obat);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: Text('${obat.nama} berhasil ditambah ke keranjang!'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 1),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal masuk keranjang, coba lagi.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Image.asset('assets/images/Logo_Mediva.png', height: 38),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                tooltip: 'Notifikasi',
                icon: const Icon(Icons.notifications_outlined),
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => NotificationScreen(
                        onOpenCart: widget.onOpenCart,
                      ),
                    ),
                  );
                  if (mounted) {
                    _fetchData();
                  }
                },
              ),
              if (unreadNotifCount > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: colorScheme.error,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      unreadNotifCount.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. HERO HEADER CARD + INTEGRATED SEARCH BAR
              _buildHeroHeader(colorScheme, isDark),

              const SizedBox(height: 22),

              // 2. REKOMENDASI UNTUKMU (AUTO-SCROLL KIRI -> KANAN)
              _buildSectionHeader(
                icon: Icons.auto_awesome_rounded,
                title: 'Rekomendasi Untukmu',
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(
                      alpha: isDark ? 0.20 : 0.10,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Pilihan Mediva',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? const Color(0xFF90CAF9)
                          : AppColors.primary,
                    ),
                  ),
                ),
                colorScheme: colorScheme,
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 196,
                child: Builder(
                  builder: (context) {
                    if (_isInitialLoading) {
                      return const HomeRecommendationSkeleton();
                    }
                    final displayedRecommendations = recommendations.isNotEmpty
                        ? recommendations
                        : medicines.take(6).toList();
                    return AutoScrollRecommendations(
                      items: displayedRecommendations,
                      onTapMedicine: (obat) => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ObatDetailScreen(obat: obat),
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 22),

              // 3. KATEGORI PILLS
              _buildSectionHeader(
                icon: Icons.category_rounded,
                title: 'Kategori',
                colorScheme: colorScheme,
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 42,
                child: _isInitialLoading && categories.isEmpty
                    ? const HomeCategorySkeleton()
                    : ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        children: [
                          _buildCategoryChip(
                            'Semua',
                            null,
                            colorScheme,
                            isDark,
                          ),
                          ...categories.map(
                            (kategori) => _buildCategoryChip(
                              kategori.nama,
                              kategori.id,
                              colorScheme,
                              isDark,
                            ),
                          ),
                        ],
                      ),
              ),

              const SizedBox(height: 22),

              // 4. KATALOG OBAT DENGAN EFEK SHIMMER
              _buildSectionHeader(
                icon: Icons.local_pharmacy_rounded,
                title: 'Katalog Obat',
                trailing: !_isCatalogLoading
                    ? Text(
                        '${medicines.length} produk',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface.withValues(alpha: 0.58),
                        ),
                      )
                    : null,
                colorScheme: colorScheme,
              ),
              const SizedBox(height: 12),
              _isCatalogLoading
                  ? const HomeCatalogGridSkeleton()
                  : medicines.isEmpty
                      ? Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 36,
                            horizontal: 20,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: colorScheme.outline.withValues(alpha: 0.16),
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.search_off_rounded,
                                size: 42,
                                color: colorScheme.primary.withValues(alpha: 0.45),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Obat tidak ditemukan',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Coba kata kunci lain atau pilih kategori Semua.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: colorScheme.onSurface
                                      .withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          ),
                        )
                      : GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          shrinkWrap: true,
                          itemCount: medicines.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 0.63,
                          ),
                          itemBuilder: (context, index) {
                            return _buildCatalogCard(
                              obat: medicines[index],
                              index: index,
                              colorScheme: colorScheme,
                              isDark: isDark,
                            );
                          },
                        ),
            ],
          ),
        ),
      ),
      floatingActionButton: ListenableBuilder(
        listenable: AiChatService.instance,
        builder: (context, _) {
          final chatService = AiChatService.instance;
          return FloatingActionButton(
            onPressed: _showChatSheet,
            tooltip: 'Mediva AI Assistant',
            backgroundColor: colorScheme.primary,
            elevation: 4,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                const MedivaRobotAvatar(size: 40),
                if (chatService.isSending)
                  const SizedBox(
                    width: 46,
                    height: 46,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  ),
                if (chatService.hasUnreadReply && !chatService.isSending)
                  Positioned(
                    right: -6,
                    top: -6,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: Colors.greenAccent.shade400,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeroHeader(ColorScheme colorScheme, bool isDark) {
    final isTyping = _searchController.text.isNotEmpty;
    final isSearchActive = _isSearchHovered || _isSearchFocused || isTyping;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [
                  Color(0xFF0D254C),
                  Color(0xFF153B75),
                  Color(0xFF19519E),
                ]
              : const [
                  AppColors.primary,
                  AppColors.primaryLight,
                  Color(0xFF29B6F6),
                ],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: isDark ? 0.35 : 0.24),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            // Ornamen lingkaran 2D halus di latar hero
            Positioned(
              right: -28,
              top: -32,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.10),
                ),
              ),
            ),
            Positioned(
              right: 22,
              top: 18,
              child: Icon(
                Icons.local_hospital_rounded,
                size: 56,
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _timeGreeting(),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.86),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 3),
                  _isInitialLoading && !_hasLoadedProfile
                      ? const HomeGreetingSkeleton()
                      : Text(
                          'Halo, $namaUser!',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                  const SizedBox(height: 4),
                  Text(
                    'Cari obat asli & tanyakan keluhan ke Mediva AI.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  MouseRegion(
                    onEnter: (_) => setState(() => _isSearchHovered = true),
                    onExit: (_) => setState(() => _isSearchHovered = false),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: isSearchActive ? 0.18 : 0.10,
                            ),
                            blurRadius: isSearchActive ? 14 : 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: TextField(
                        controller: _searchController,
                        focusNode: _searchFocusNode,
                        onChanged: _onSearchChanged,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (value) {
                          _searchDebounce?.cancel();
                          currentSearch = value;
                          _fetchCatalogOnly();
                        },
                        style: TextStyle(
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Cari obat atau keluhan...',
                          hintStyle: TextStyle(
                            color: isDark
                                ? Colors.white60
                                : const Color(0xFF64748B),
                            fontSize: 13.5,
                          ),
                          filled: true,
                          fillColor: isDark
                              ? const Color(0xFF1B2433)
                              : Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: isDark
                                ? const Color(0xFF64B5F6)
                                : AppColors.primary,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: Colors.white.withValues(alpha: 0.45),
                              width: 1.2,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: Color(0xFF4DD0FF),
                              width: 2.0,
                            ),
                          ),
                          suffixIcon: (currentSearch != null &&
                                  currentSearch!.trim().isNotEmpty)
                              ? IconButton(
                                  tooltip: 'Hapus pencarian',
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () {
                                    _searchDebounce?.cancel();
                                    _searchController.clear();
                                    setState(() {
                                      currentSearch = null;
                                    });
                                    _fetchCatalogOnly();
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required ColorScheme colorScheme,
    Widget? trailing,
  }) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: colorScheme.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 17, color: colorScheme.primary),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _buildCatalogCard({
    required Medicine obat,
    required int index,
    required ColorScheme colorScheme,
    required bool isDark,
  }) {
    final imageUrl = obat.fotoUrl;
    final bool isOutOfStock = obat.stokTotal <= 0;

    return Material(
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ObatDetailScreen(obat: obat),
          ),
        ),
        borderRadius: BorderRadius.circular(16),
        child: CatalogCardShimmerOverlay(
          phaseOffset: (index % 6) * 0.14,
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
                      .withValues(alpha: isDark ? 0.24 : 0.07),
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
                                errorBuilder: (context, error, stackTrace) =>
                                    Center(
                                  child: Icon(
                                    Icons.medication_rounded,
                                    size: 46,
                                    color: colorScheme.primary
                                        .withValues(alpha: 0.42),
                                  ),
                                ),
                              )
                            : Center(
                                child: Icon(
                                  Icons.medication_rounded,
                                  size: 46,
                                  color: colorScheme.primary
                                      .withValues(alpha: 0.42),
                                ),
                              ),
                      ),
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: isOutOfStock
                                ? AppColors.danger.withValues(alpha: 0.92)
                                : obat.isObatKeras
                                    ? const Color(0xFFE65100)
                                        .withValues(alpha: 0.92)
                                    : AppColors.success.withValues(alpha: 0.90),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            isOutOfStock
                                ? 'Habis'
                                : obat.isObatKeras
                                    ? 'Obat Keras'
                                    : 'Tersedia',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        obat.nama,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Stok: ${obat.stokTotal}',
                        style: TextStyle(
                          fontSize: 11,
                          color: colorScheme.onSurface.withValues(alpha: 0.56),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Rp ${formatRupiah(obat.harga)}',
                        style: TextStyle(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        height: 36,
                        child: ElevatedButton.icon(
                          onPressed:
                              isOutOfStock ? null : () => _handleAddToCart(obat),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: Icon(
                            obat.isObatKeras
                                ? Icons.lock_outline_rounded
                                : Icons.add_shopping_cart_rounded,
                            size: 15,
                          ),
                          label: const Text(
                            'Tambah',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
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
    );
  }

  Widget _buildCategoryChip(
    String title,
    int? kategoriId,
    ColorScheme colorScheme,
    bool isDark,
  ) {
    final bool isSelected = currentKategoriId == kategoriId;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (currentKategoriId == kategoriId) return;
            setState(() {
              currentKategoriId = kategoriId;
            });
            _fetchData(reloadCategories: false);
          },
          borderRadius: BorderRadius.circular(22),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? colorScheme.primary : colorScheme.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isSelected
                    ? colorScheme.primary
                    : colorScheme.primary.withValues(alpha: isDark ? 0.30 : 0.20),
                width: 1.2,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: colorScheme.primary.withValues(alpha: 0.28),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : const [],
            ),
            child: Center(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected
                      ? Colors.white
                      : (isDark ? Colors.white70 : const Color(0xFF1E293B)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
