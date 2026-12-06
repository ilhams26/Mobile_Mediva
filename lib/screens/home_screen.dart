import 'dart:async';

import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../models/medicine.dart';
import '../models/medicine_category.dart';
import '../services/ai_chat_service.dart';
import '../services/api_service.dart';
import '../services/cart_service.dart';
import '../utils/currency_formatter.dart';
import '../widgets/ai_chat_bottom_sheet.dart';
import 'cart_screen.dart';
import 'notification_screen.dart';
import 'obat_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Medicine> medicines = [];
  List<Medicine> recommendations = [];
  List<MedicineCategory> categories = [];
  bool isLoading = true;
  int unreadNotifCount = 0;

  String? currentSearch;
  int? currentKategoriId;
  String namaUser = "Pengguna";

  final TextEditingController _searchController = TextEditingController();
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
    _fetchData();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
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
    setState(() => isLoading = true);
    final data = await ApiService.getMedicines(
      search: currentSearch,
      kategoriId: currentKategoriId,
    );
    if (!mounted) return;
    setState(() {
      medicines = data;
      isLoading = false;
    });
  }

  Future<void> _fetchData({bool reloadCategories = true}) async {
    setState(() => isLoading = true);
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
      }
      categories = categoryData;
      recommendations = recommendationData;
      medicines = data;
      unreadNotifCount = unreadCount;
      isLoading = false;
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
                      builder: (context) => const NotificationScreen(),
                    ),
                  );
                  _fetchData();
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
          IconButton(
            icon: const Icon(Icons.shopping_cart_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const CartScreen()),
            ).then((_) => _fetchData()),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchData,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Halo, $namaUser!",
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                textInputAction: TextInputAction.search,
                onSubmitted: (value) {
                  _searchDebounce?.cancel();
                  currentSearch = value;
                  _fetchCatalogOnly();
                },
                decoration: InputDecoration(
                  hintText: 'Cari obat atau keluhan (cth: demam, maag)...',
                  prefixIcon: Icon(Icons.search, color: colorScheme.primary),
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
                    final displayedRecommendations =
                        recommendations.isNotEmpty
                            ? recommendations
                            : medicines.take(5).toList();
                    if (displayedRecommendations.isEmpty) {
                      return Center(
                        child: Text(
                          isLoading
                              ? "Memuat rekomendasi..."
                              : "Belum ada rekomendasi obat.",
                          style: const TextStyle(color: Colors.grey),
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
                                color: colorScheme.primary.withOpacity(0.5),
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
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _buildCategoryChip("Semua", null, colorScheme, isDark),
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
              isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : medicines.isEmpty
                  ? const Center(child: Text("Obat tidak ditemukan"))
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
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    "Obat Keras! Wajib lampirkan resep di halaman detail.",
                                                  ),
                                                  backgroundColor:
                                                      Colors.orange,
                                                  duration: Duration(
                                                    seconds: 2,
                                                  ),
                                                ),
                                              );
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (context) =>
                                                      ObatDetailScreen(
                                                    obat: obat,
                                                  ),
                                                ),
                                              );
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
            backgroundColor: colorScheme.primary,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                const Text("🤖", style: TextStyle(fontSize: 24)),
                if (chatService.isSending)
                  const SizedBox(
                    width: 44,
                    height: 44,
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
