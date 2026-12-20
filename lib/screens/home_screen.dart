import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../config/api_config.dart';
import '../models/medicine.dart';
import '../models/medicine_category.dart';
import '../services/ai_chat_service.dart';
import '../services/api_service.dart';
import '../services/cart_service.dart';
import '../utils/currency_formatter.dart';
import '../widgets/ai_chat_bottom_sheet.dart';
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

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Image.asset('assets/images/Logo_Mediva.png', height: 40),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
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
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _isInitialLoading && !_hasLoadedProfile
                  ? const HomeGreetingSkeleton()
                  : Text(
                      "Halo, $namaUser!",
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
              const SizedBox(height: 20),
              Builder(
                builder: (context) {
                  final isTyping = _searchController.text.isNotEmpty;
                  final isSearchActive =
                      _isSearchHovered || _isSearchFocused || isTyping;
                  final searchFillColor = isSearchActive
                      ? (isDark ? const Color(0xFF283241) : Colors.white)
                      : (isDark
                          ? const Color(0xFF1F242C)
                          : const Color(0xFFF1F5F9));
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
                          hoverColor: isDark
                              ? const Color(0xFF283241)
                              : Colors.white,
                          prefixIcon: Icon(Icons.search, color: borderColor),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: isSearchActive
                                  ? borderColor
                                  : borderColor.withValues(alpha: 0.8),
                              width: isSearchActive ? 2.0 : 1.5,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: borderColor,
                              width: 2.2,
                            ),
                          ),
                          suffixIcon: (currentSearch != null &&
                                  currentSearch!.trim().isNotEmpty)
                              ? IconButton(
                                  icon: const Icon(Icons.close),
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
                },
              ),
              const SizedBox(height: 25),
              const Text(
                "Rekomendasi Untukmu",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              // Smart Product Recommendations (GET /api/katalog/rekomendasi)
              SizedBox(
                height: 180,
                child: Builder(
                  builder: (context) {
                    if (_isInitialLoading) {
                      return const HomeRecommendationSkeleton();
                    }
                    final displayedRecommendations =
                        recommendations.isNotEmpty
                            ? recommendations
                            : medicines.take(5).toList();
                    if (displayedRecommendations.isEmpty) {
                      return const Center(
                        child: Text(
                          "Belum ada rekomendasi obat.",
                          style: TextStyle(color: Colors.grey),
                        ),
                      );
                    }
                    return ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: displayedRecommendations.length,
                      itemBuilder: (context, index) {
                        final obat = displayedRecommendations[index];
                        final imageUrl = obat.fotoUrl;
                        return GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ObatDetailScreen(obat: obat),
                            ),
                          ),
                          child: Container(
                            width: 140,
                            margin: const EdgeInsets.only(right: 12),
                            decoration: BoxDecoration(
                              color: colorScheme.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: colorScheme.primary.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(12),
                                    ),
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
                                            errorBuilder: (_, __, ___) =>
                                                const Center(
                                              child: Icon(
                                                Icons.medication,
                                                color: Colors.grey,
                                              ),
                                            ),
                                          )
                                        : const Center(
                                            child: Icon(
                                              Icons.medication,
                                              color: Colors.grey,
                                            ),
                                          ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        obat.nama,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        "Rp ${formatRupiah(obat.harga)}",
                                        style: TextStyle(
                                          color: colorScheme.primary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),

              const SizedBox(height: 25),
              const Text(
                "Kategori",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: _isInitialLoading && categories.isEmpty
                    ? const HomeCategorySkeleton()
                    : ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _buildCategoryChip(
                            "Semua",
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
              const SizedBox(height: 25),
              const Text(
                "Katalog Obat",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 15),
              _isCatalogLoading
                  ? const HomeCatalogGridSkeleton()
                  : medicines.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Text("Obat tidak ditemukan"),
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
                        childAspectRatio: 0.65,
                      ),
                      itemBuilder: (context, index) {
                        final obat = medicines[index];
                        final imageUrl = obat.fotoUrl;

                        return GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  ObatDetailScreen(obat: obat),
                            ),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: colorScheme.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: colorScheme.primary),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(12),
                                    ),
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
                                            errorBuilder:
                                                (context, error, stackTrace) =>
                                                    const Center(
                                              child: Icon(
                                                Icons.medication,
                                                size: 50,
                                                color: Colors.grey,
                                              ),
                                            ),
                                          )
                                        : const Center(
                                            child: Icon(
                                              Icons.medication,
                                              size: 50,
                                              color: Colors.grey,
                                            ),
                                          ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        obat.nama,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        "Rp ${formatRupiah(obat.harga)}",
                                        style: TextStyle(
                                          color: colorScheme.primary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton(
                                          onPressed: () async {
                                            if (obat.isObatKeras) {
                                              try {
                                                await CartService.addToCart(
                                                  obat,
                                                );
                                                if (!context.mounted) return;
                                                final messenger =
                                                    ScaffoldMessenger.of(
                                                  context,
                                                );
                                                messenger.clearSnackBars();
                                                messenger.showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      "${obat.nama} masuk keranjang dalam kondisi terkunci. Unggah resep agar divalidasi staf.",
                                                    ),
                                                    backgroundColor:
                                                        Colors.orange.shade800,
                                                    duration: const Duration(
                                                      seconds: 3,
                                                    ),
                                                    action: SnackBarAction(
                                                      label: 'Keranjang',
                                                      textColor: Colors.white,
                                                      onPressed: () {
                                                        if (widget.onOpenCart !=
                                                            null) {
                                                          widget.onOpenCart!(
                                                            targetObatId:
                                                                obat.id,
                                                          );
                                                        } else {
                                                          Navigator.push(
                                                            context,
                                                            MaterialPageRoute(
                                                              builder: (_) =>
                                                                  CartScreen(
                                                                targetObatId:
                                                                    obat.id,
                                                              ),
                                                            ),
                                                          );
                                                        }
                                                      },
                                                    ),
                                                  ),
                                                );
                                              } catch (e) {
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(
                                                    context,
                                                  ).showSnackBar(
                                                    const SnackBar(
                                                      content: Text(
                                                        "Gagal masuk keranjang, coba lagi.",
                                                      ),
                                                      backgroundColor:
                                                          Colors.red,
                                                    ),
                                                  );
                                                }
                                              }
                                            } else {
                                              try {
                                                await CartService.addToCart(
                                                  obat,
                                                );
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(
                                                    context,
                                                  ).showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        "${obat.nama} berhasil ditambah ke keranjang!",
                                                      ),
                                                      backgroundColor:
                                                          Colors.green,
                                                      duration: const Duration(
                                                        seconds: 1,
                                                      ),
                                                    ),
                                                  );
                                                }
                                              } catch (e) {
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(
                                                    context,
                                                  ).showSnackBar(
                                                    const SnackBar(
                                                      content: Text(
                                                        "Gagal masuk keranjang, coba lagi.",
                                                      ),
                                                      backgroundColor:
                                                          Colors.red,
                                                    ),
                                                  );
                                                }
                                              }
                                            }
                                          },
                                          child: const Text("Tambah"),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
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

  Widget _buildCategoryChip(
    String title,
    int? kategoriId,
    ColorScheme colorScheme,
    bool isDark,
  ) {
    bool isSelected = currentKategoriId == kategoriId;
    return Container(
      margin: const EdgeInsets.only(right: 10),
      child: FilterChip(
        label: Text(
          title,
          style: TextStyle(
            color: isSelected ? Colors.white : colorScheme.onSurface,
          ),
        ),
        selected: isSelected,
        onSelected: (bool value) {
          setState(() {
            currentKategoriId = kategoriId;
            _fetchData(reloadCategories: false);
          });
        },
        selectedColor: colorScheme.primary,
        backgroundColor: colorScheme.surface,
      ),
    );
  }
}
