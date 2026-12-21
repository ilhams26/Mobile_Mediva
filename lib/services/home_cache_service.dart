import '../models/medicine.dart';
import '../models/medicine_category.dart';
import '../models/paginated_medicines.dart';

class _CacheEntry<T> {
  final T value;
  final DateTime savedAt;
  final Duration ttl;

  const _CacheEntry({
    required this.value,
    required this.savedAt,
    required this.ttl,
  });

  bool isFresh(DateTime now) => now.difference(savedAt) < ttl;
}

/// Snapshot metadata ringan pengguna pada Beranda.
class HomeUserMeta {
  final String? username;
  final int unreadNotifCount;

  const HomeUserMeta({
    this.username,
    this.unreadNotifCount = 0,
  });
}

/// In-memory Stale-While-Revalidate (SWR) cache untuk Beranda Mediva.
///
/// - Data yang masih *fresh* (< TTL) ditampilkan instan tanpa request jaringan.
/// - Data yang sudah *stale* (>= TTL) tetap ditampilkan sementara sambil
///   direvalidasi di latar belakang agar bebas flash skeleton.
/// - Response error atau kosong tidak pernah menimpa cache yang valid.
/// - Seluruh cache dibersihkan saat logout/ganti akun, dan katalog + rekomendasi
///   diinvalidasi setelah checkout berhasil agar stok selalu akurat.
class HomeCacheService {
  HomeCacheService._({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  /// Buat instance terpisah untuk pengujian unit.
  HomeCacheService.forTest({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  static final HomeCacheService instance = HomeCacheService._();

  static const Duration categoriesTtl = Duration(minutes: 10);
  static const Duration recommendationsTtl = Duration(minutes: 3);
  static const Duration userMetaTtl = Duration(minutes: 1);
  static const Duration catalogBrowseTtl = Duration(minutes: 2);
  static const Duration catalogSearchTtl = Duration(minutes: 1);
  static const int maxSearchEntries = 15;

  final DateTime Function() _clock;

  _CacheEntry<List<MedicineCategory>>? _categories;
  _CacheEntry<List<Medicine>>? _recommendations;
  _CacheEntry<HomeUserMeta>? _userMeta;

  /// Keyed by `"${kategoriId ?? 'all'}|${search?.trim().toLowerCase() ?? ''}"`.
  /// Menyimpan daftar halaman yang sudah dimuat (mendukung LRU via urutan map).
  final Map<String, _CacheEntry<PaginatedMedicines>> _catalogEntries = {};

  static String catalogKey({int? kategoriId, String? search}) {
    final normalizedSearch = (search ?? '').trim().toLowerCase();
    return '${kategoriId ?? 'all'}|$normalizedSearch';
  }

  static bool _isSearchKey(String key) {
    final separatorIndex = key.indexOf('|');
    return separatorIndex != -1 && separatorIndex + 1 < key.length;
  }

  // ── Categories ────────────────────────────────────────────────────────

  List<MedicineCategory>? getFreshCategories() =>
      _categories != null && _categories!.isFresh(_clock())
          ? List<MedicineCategory>.unmodifiable(_categories!.value)
          : null;

  List<MedicineCategory>? getStaleCategories() => _categories != null
      ? List<MedicineCategory>.unmodifiable(_categories!.value)
      : null;

  void setCategories(List<MedicineCategory> items) {
    if (items.isEmpty) return;
    _categories = _CacheEntry(
      value: List<MedicineCategory>.unmodifiable(items),
      savedAt: _clock(),
      ttl: categoriesTtl,
    );
  }

  // ── Recommendations ───────────────────────────────────────────────────

  List<Medicine>? getFreshRecommendations() =>
      _recommendations != null && _recommendations!.isFresh(_clock())
          ? List<Medicine>.unmodifiable(_recommendations!.value)
          : null;

  List<Medicine>? getStaleRecommendations() => _recommendations != null
      ? List<Medicine>.unmodifiable(_recommendations!.value)
      : null;

  void setRecommendations(List<Medicine> items) {
    if (items.isEmpty) return;
    _recommendations = _CacheEntry(
      value: List<Medicine>.unmodifiable(items),
      savedAt: _clock(),
      ttl: recommendationsTtl,
    );
  }

  // ── User Meta (greeting + unread notification count) ──────────────────

  HomeUserMeta? getFreshUserMeta() =>
      _userMeta != null && _userMeta!.isFresh(_clock())
          ? _userMeta!.value
          : null;

  HomeUserMeta? getStaleUserMeta() => _userMeta?.value;

  void setUserMeta({String? username, required int unreadNotifCount}) {
    final effectiveName = (username != null && username.trim().isNotEmpty)
        ? username.trim()
        : _userMeta?.value.username;
    _userMeta = _CacheEntry(
      value: HomeUserMeta(
        username: effectiveName,
        unreadNotifCount: unreadNotifCount,
      ),
      savedAt: _clock(),
      ttl: userMetaTtl,
    );
  }

  // ── Catalog Pages ─────────────────────────────────────────────────────

  PaginatedMedicines? getFreshCatalog({int? kategoriId, String? search}) {
    final key = catalogKey(kategoriId: kategoriId, search: search);
    final entry = _catalogEntries[key];
    if (entry == null || !entry.isFresh(_clock())) return null;
    _touchKey(key, entry);
    return entry.value;
  }

  PaginatedMedicines? getStaleCatalog({int? kategoriId, String? search}) {
    final key = catalogKey(kategoriId: kategoriId, search: search);
    final entry = _catalogEntries[key];
    if (entry == null) return null;
    _touchKey(key, entry);
    return entry.value;
  }

  void setCatalog(
    PaginatedMedicines pageData, {
    int? kategoriId,
    String? search,
  }) {
    // Jangan cache respons kosong/error agar gangguan jaringan sementara tidak mengunci layar.
    if (pageData.items.isEmpty) return;

    final key = catalogKey(kategoriId: kategoriId, search: search);
    final isSearch = _isSearchKey(key);
    final entry = _CacheEntry(
      value: PaginatedMedicines(
        items: List<Medicine>.unmodifiable(pageData.items),
        currentPage: pageData.currentPage,
        lastPage: pageData.lastPage,
        total: pageData.total,
      ),
      savedAt: _clock(),
      ttl: isSearch ? catalogSearchTtl : catalogBrowseTtl,
    );

    _catalogEntries.remove(key);
    _catalogEntries[key] = entry;
    _evictOverflowSearchEntries();
  }

  void _touchKey(String key, _CacheEntry<PaginatedMedicines> entry) {
    _catalogEntries.remove(key);
    _catalogEntries[key] = entry;
  }

  void _evictOverflowSearchEntries() {
    final searchKeys = _catalogEntries.keys.where(_isSearchKey).toList();
    if (searchKeys.length <= maxSearchEntries) return;
    final removeCount = searchKeys.length - maxSearchEntries;
    for (int i = 0; i < removeCount; i++) {
      _catalogEntries.remove(searchKeys[i]);
    }
  }

  // ── Invalidation ──────────────────────────────────────────────────────

  /// Hapus cache katalog & rekomendasi (mis. setelah checkout berhasil agar stok segar).
  void invalidateCatalogAndRecommendations() {
    _catalogEntries.clear();
    _recommendations = null;
  }

  /// Hapus seluruh cache (mis. saat logout, login ulang, atau ganti akun).
  void clearAll() {
    _categories = null;
    _recommendations = null;
    _userMeta = null;
    _catalogEntries.clear();
  }

  int get searchCacheCount =>
      _catalogEntries.keys.where(_isSearchKey).length;
}
