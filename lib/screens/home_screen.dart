import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../config/api_config.dart';
import '../config/app_theme.dart';
import '../models/medicine.dart';
import '../models/medicine_category.dart';
import '../models/paginated_medicines.dart';
import '../services/ai_chat_service.dart';
import '../services/api_service.dart';
import '../services/cart_service.dart';
import '../services/home_cache_service.dart';
import '../utils/currency_formatter.dart';
import '../widgets/ai_chat_bottom_sheet.dart';
import '../widgets/auto_scroll_recommendations.dart';
import '../widgets/mediva_robot_2d.dart';
import '../widgets/shimmer_skeleton.dart';
import 'cart_screen.dart';
import 'notification_screen.dart';
import 'obat_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.onOpenCart,
    this.isActive = true,
  });

  final void Function({int? targetObatId, int? targetResepId})? onOpenCart;
  final bool isActive;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  static const int _catalogPerPage = 12;

  List<Medicine> medicines = [];
  List<Medicine> recommendations = [];
  List<MedicineCategory> categories = [];
  bool _isInitialLoading = true;
  bool _isCatalogLoading = true;
  bool _isLoadingMore = false;
  bool _hasLoadedProfile = false;
  int _currentPage = 1;
  int _lastPage = 1;
  int _totalProducts = 0;
  int _catalogRequestId = 0;
  int unreadNotifCount = 0;

  String? currentSearch;
  int? currentKategoriId;
  String namaUser = "Pengguna";

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _isSearchHovered = false;
  bool _isSearchFocused = false;
  Timer? _searchDebounce;

  /// Satu AnimationController bersama (tiap 3 detik) untuk seluruh kartu katalog;
  /// otomatis dijeda saat tab Beranda tidak aktif agar hemat CPU & baterai.
  late final AnimationController _catalogShimmerController;

  bool get _hasMorePages => _currentPage < _lastPage;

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

  void _syncShimmerTicker() {
    if (widget.isActive) {
      if (!_catalogShimmerController.isAnimating) {
        _catalogShimmerController.repeat();
      }
    } else {
      if (_catalogShimmerController.isAnimating) {
        _catalogShimmerController.stop();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _catalogShimmerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    _syncShimmerTicker();
    _searchFocusNode.addListener(_onSearchFocusChanged);
    _scrollController.addListener(_onScroll);
    _loadHomeData();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) {
      _syncShimmerTicker();
      if (widget.isActive) {
        _loadHomeData(force: false);
      }
    }
  }

  void _onSearchFocusChanged() {
    if (!mounted) return;
    setState(() {
      _isSearchFocused = _searchFocusNode.hasFocus;
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_isCatalogLoading || _isLoadingMore || !_hasMorePages) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 280) {
      _loadNextPage();
    }
  }

  @override
  void dispose() {
    _catalogShimmerController.dispose();
    _searchDebounce?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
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

  void _applyCatalogState(PaginatedMedicines pageData) {
    medicines = List<Medicine>.from(pageData.items);
    _currentPage = pageData.currentPage;
    _lastPage = pageData.lastPage;
    _totalProducts = pageData.total;
  }

  Future<void> _fetchCatalogOnly({bool force = false}) async {
    if (!mounted) return;
    final cache = HomeCacheService.instance;
    final int? targetKategori = currentKategoriId;
    final String? targetSearch = currentSearch;
    final int requestId = ++_catalogRequestId;

    if (!force) {
      final fresh = cache.getFreshCatalog(
        kategoriId: targetKategori,
        search: targetSearch,
      );
      if (fresh != null) {
        setState(() {
          _applyCatalogState(fresh);
          _isCatalogLoading = false;
          _isLoadingMore = false;
        });
        return;
      }

      final stale = cache.getStaleCatalog(
        kategoriId: targetKategori,
        search: targetSearch,
      );
      if (stale != null) {
        setState(() {
          _applyCatalogState(stale);
          _isCatalogLoading = false;
          _isLoadingMore = false;
        });
      } else {
        setState(() {
          _isCatalogLoading = true;
          _isLoadingMore = false;
        });
      }
    } else {
      setState(() {
        _isCatalogLoading = true;
        _isLoadingMore = false;
      });
    }

    final pageData = await ApiService.getMedicinesPage(
      search: targetSearch,
      kategoriId: targetKategori,
      page: 1,
      perPage: _catalogPerPage,
    );

    if (!mounted || requestId != _catalogRequestId) return;

    if (pageData != null) {
      cache.setCatalog(
        pageData,
        kategoriId: targetKategori,
        search: targetSearch,
      );
      setState(() {
        _applyCatalogState(pageData);
        _isCatalogLoading = false;
        _isLoadingMore = false;
      });
    } else {
      setState(() {
        _isCatalogLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  Future<void> _loadNextPage() async {
    if (_isLoadingMore || _isCatalogLoading || !_hasMorePages) return;
    final int requestId = _catalogRequestId;
    final int nextPage = _currentPage + 1;
    final int? targetKategori = currentKategoriId;
    final String? targetSearch = currentSearch;

    setState(() => _isLoadingMore = true);

    final pageData = await ApiService.getMedicinesPage(
      search: targetSearch,
      kategoriId: targetKategori,
      page: nextPage,
      perPage: _catalogPerPage,
    );

    if (!mounted || requestId != _catalogRequestId) return;

    if (pageData != null) {
      final existingIds = medicines.map((m) => m.id).toSet();
      final merged = List<Medicine>.from(medicines);
      for (final item in pageData.items) {
        if (existingIds.add(item.id)) {
          merged.add(item);
        }
      }
      final combined = PaginatedMedicines(
        items: merged,
        currentPage: pageData.currentPage,
        lastPage: pageData.lastPage,
        total: pageData.total,
      );
      HomeCacheService.instance.setCatalog(
        combined,
        kategoriId: targetKategori,
        search: targetSearch,
      );
      setState(() {
        _applyCatalogState(combined);
        _isLoadingMore = false;
      });
    } else {
      setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _loadHomeData({bool force = false}) async {
    final cache = HomeCacheService.instance;
    final cachedMeta = force ? null : cache.getStaleUserMeta();
    final cachedCategories = force ? null : cache.getStaleCategories();
    final cachedRecommendations =
        force ? null : cache.getStaleRecommendations();

    final needMeta = force || cache.getFreshUserMeta() == null;
    final needCategories = force || cache.getFreshCategories() == null;
    final needRecommendations =
        force || cache.getFreshRecommendations() == null;

    if (mounted) {
      setState(() {
        if (cachedMeta != null) {
          if (cachedMeta.username != null && cachedMeta.username!.isNotEmpty) {
            namaUser = cachedMeta.username!;
            _hasLoadedProfile = true;
          }
          unreadNotifCount = cachedMeta.unreadNotifCount;
        }
        if (cachedCategories != null) {
          categories = cachedCategories;
        }
        if (cachedRecommendations != null) {
          recommendations = cachedRecommendations;
        }
        _isInitialLoading = force ||
            (cachedCategories == null && cachedRecommendations == null);
      });
    }

    final List<Future<void>> tasks = [];

    if (needMeta) {
      tasks.add(() async {
        final results = await Future.wait<dynamic>([
          ApiService.getUnreadNotificationCount(),
          _hasLoadedProfile && !force
              ? Future<dynamic>.value(null)
              : ApiService.getProfile(),
        ]);
        final int newUnread = results[0] as int;
        final profile = results[1];
        final String? newName = profile?.username?.toString();
        cache.setUserMeta(
          username: newName ?? ( _hasLoadedProfile ? namaUser : null),
          unreadNotifCount: newUnread,
        );
        if (!mounted) return;
        setState(() {
          if (newName != null && newName.isNotEmpty) {
            namaUser = newName;
            _hasLoadedProfile = true;
          }
          unreadNotifCount = newUnread;
        });
      }());
    }

    if (needCategories) {
      tasks.add(() async {
        final categoryData = await ApiService.getCategories();
        if (categoryData.isNotEmpty) {
          cache.setCategories(categoryData);
        }
        if (!mounted) return;
        setState(() {
          if (categoryData.isNotEmpty) {
            categories = categoryData;
          }
        });
      }());
    }

    if (needRecommendations) {
      tasks.add(() async {
        final recData = await ApiService.getRecommendations(limit: 10);
        if (recData.isNotEmpty) {
          cache.setRecommendations(recData);
        }
        if (!mounted) return;
        setState(() {
          if (recData.isNotEmpty) {
            recommendations = recData;
          }
        });
      }());
    }

    tasks.add(_fetchCatalogOnly(force: force));

    await Future.wait(tasks);

    if (!mounted) return;
    setState(() {
      _isInitialLoading = false;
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
                    _loadHomeData(force: true);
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
        onRefresh: () => _loadHomeData(force: true),
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. SAPAAN RINGKAS SATU BARIS
                    _isInitialLoading && !_hasLoadedProfile
                        ? const HomeGreetingSkeleton()
                        : Text(
                            '${_timeGreeting()} $namaUser',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.2,
                            ),
                          ),
                    const SizedBox(height: 14),

                    // 2. PENCARIAN OBAT
                    _buildSearchBar(colorScheme, isDark),

                    const SizedBox(height: 22),

                    // 3. REKOMENDASI UNTUKMU (dijeda saat tab Beranda tidak aktif)
                    const Text(
                      'Rekomendasi Untukmu',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 186,
                      child: Builder(
                        builder: (context) {
                          if (_isInitialLoading && recommendations.isEmpty) {
                            return const HomeRecommendationSkeleton();
                          }
                          final displayedRecommendations =
                              recommendations.isNotEmpty
                                  ? recommendations
                                  : medicines.take(6).toList();
                          return TickerMode(
                            enabled: widget.isActive,
                            child: AutoScrollRecommendations(
                              items: displayedRecommendations,
                              onTapMedicine: (obat, heroTag) => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ObatDetailScreen(
                                    obat: obat,
                                    heroTag: heroTag,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 22),

                    // 4. KATEGORI (TANPA IKON KIRI, BISA DI-SCROLL / DRAG MOUSE & SENTUH)
                    const Text(
                      'Kategori',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 42,
                      child: _isInitialLoading && categories.isEmpty
                          ? const HomeCategorySkeleton()
                          : ListView(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(
                                parent: AlwaysScrollableScrollPhysics(),
                              ),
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

                    // 5. HEADER KATALOG OBAT
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Katalog Obat',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (!_isCatalogLoading)
                          Text(
                            '$_totalProducts produk',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color:
                                  colorScheme.onSurface.withValues(alpha: 0.58),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),

            // 6. KATALOG OBAT LAZY-LOADED (SliverGrid viewport recycling)
            if (_isCatalogLoading)
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 92),
                sliver: SliverToBoxAdapter(
                  child: HomeCatalogGridSkeleton(),
                ),
              )
            else if (medicines.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 92),
                sliver: SliverToBoxAdapter(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: 36,
                      horizontal: 20,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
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
                            color:
                                colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else ...[
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid(
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.63,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _buildCatalogCard(
                      obat: medicines[index],
                      colorScheme: colorScheme,
                      isDark: isDark,
                    ),
                    childCount: medicines.length,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
                  child: Center(
                    child: _isLoadingMore
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          ],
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

  Widget _buildSearchBar(ColorScheme colorScheme, bool isDark) {
    final isTyping = _searchController.text.isNotEmpty;
    final isSearchActive = _isSearchHovered || _isSearchFocused || isTyping;
    final searchFillColor = isSearchActive
        ? (isDark ? const Color(0xFF283241) : Colors.white)
        : (isDark ? const Color(0xFF1F242C) : const Color(0xFFF8FBFF));
    final borderColor = colorScheme.primary;

    return MouseRegion(
      onEnter: (_) => setState(() => _isSearchHovered = true),
      onExit: (_) => setState(() => _isSearchHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: isSearchActive
              ? [
                  BoxShadow(
                    color: borderColor.withValues(alpha: 0.16),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : const [],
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
          decoration: InputDecoration(
            hintText: 'Cari obat atau keluhan',
            filled: true,
            fillColor: searchFillColor,
            hoverColor: isDark ? const Color(0xFF283241) : Colors.white,
            prefixIcon: Icon(Icons.search_rounded, color: borderColor),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: isSearchActive
                    ? borderColor
                    : borderColor.withValues(alpha: 0.7),
                width: isSearchActive ? 2.0 : 1.4,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor, width: 2.2),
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
    );
  }

  Widget _buildCatalogCard({
    required Medicine obat,
    required ColorScheme colorScheme,
    required bool isDark,
  }) {
    final imageUrl = obat.fotoUrl;
    final bool isOutOfStock = obat.stokTotal <= 0;
    final String heroTag = 'obat-catalog-${obat.id}';

    return Material(
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ObatDetailScreen(
              obat: obat,
              heroTag: heroTag,
            ),
          ),
        ),
        borderRadius: BorderRadius.circular(14),
        child: TickerMode(
          enabled: widget.isActive,
          child: CatalogCardShimmerOverlay(
            animation: _catalogShimmerController,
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
                      .withValues(alpha: isDark ? 0.22 : 0.06),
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
                                  cacheWidth: 400,
                                  filterQuality: FilterQuality.medium,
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
                      ),
                      if (obat.isObatKeras)
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF3A1818)
                                  : const Color(0xFFFFEBEE),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.red.withValues(alpha: 0.45),
                              ),
                            ),
                            child: const Text(
                              'K',
                              style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      if (isOutOfStock)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.danger.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'Habis',
                              style: TextStyle(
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
            _fetchCatalogOnly();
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
                    : colorScheme.primary.withValues(alpha: isDark ? 0.30 : 0.22),
                width: 1.2,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: colorScheme.primary.withValues(alpha: 0.24),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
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
