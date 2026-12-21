import 'package:flutter_test/flutter_test.dart';
import 'package:mediva/models/medicine.dart';
import 'package:mediva/models/medicine_category.dart';
import 'package:mediva/models/paginated_medicines.dart';
import 'package:mediva/services/home_cache_service.dart';

Medicine _med(int id, String name) => Medicine(
      id: id,
      nama: name,
      harga: 10000,
      jenis: 'biasa',
      stokTotal: 20,
      kategoriNama: 'Obat Bebas',
      deskripsi: 'Deskripsi $name',
    );

void main() {
  group('HomeCacheService SWR & invalidation', () {
    test('returns fresh cache before TTL and stale after TTL expires', () {
      var now = DateTime(2026, 12, 21, 12, 0, 0);
      final cache = HomeCacheService.forTest(clock: () => now);

      final page = PaginatedMedicines(
        items: [_med(1, 'Paracetamol 500 mg')],
        currentPage: 1,
        lastPage: 3,
        total: 35,
      );
      cache.setCatalog(page);

      // Fresh dalam TTL 2 menit
      now = now.add(const Duration(seconds: 90));
      expect(cache.getFreshCatalog()?.items.length, 1);
      expect(cache.getStaleCatalog()?.total, 35);

      // Stale setelah TTL 2 menit lewat, tapi data stale masih tersedia untuk SWR
      now = now.add(const Duration(seconds: 40));
      expect(cache.getFreshCatalog(), isNull);
      expect(cache.getStaleCatalog()?.items.first.nama, 'Paracetamol 500 mg');
    });

    test('never overwrites valid cache with empty response', () {
      final cache = HomeCacheService.forTest();
      final validPage = PaginatedMedicines(
        items: [_med(1, 'Paracetamol 500 mg')],
        currentPage: 1,
        lastPage: 1,
        total: 1,
      );
      cache.setCatalog(validPage);

      cache.setCatalog(
        const PaginatedMedicines(
          items: [],
          currentPage: 1,
          lastPage: 1,
          total: 0,
        ),
      );
      cache.setCategories([const MedicineCategory(id: 1, nama: 'Obat Bebas')]);
      cache.setCategories(const []);

      expect(cache.getFreshCatalog()?.items.length, 1);
      expect(cache.getFreshCategories()?.length, 1);
    });

    test('selective invalidation clears catalog and recommendations only', () {
      final cache = HomeCacheService.forTest();
      cache.setCategories([const MedicineCategory(id: 1, nama: 'Obat Bebas')]);
      cache.setRecommendations([_med(2, 'Ibuprofen 400 mg')]);
      cache.setCatalog(
        PaginatedMedicines(
          items: [_med(1, 'Paracetamol 500 mg')],
          currentPage: 1,
          lastPage: 1,
          total: 1,
        ),
      );
      cache.setUserMeta(username: 'ilham', unreadNotifCount: 2);

      cache.invalidateCatalogAndRecommendations();

      expect(cache.getFreshCatalog(), isNull);
      expect(cache.getFreshRecommendations(), isNull);
      expect(cache.getFreshCategories()?.length, 1);
      expect(cache.getFreshUserMeta()?.username, 'ilham');
    });

    test('clearAll removes all cached sections on logout/account switch', () {
      final cache = HomeCacheService.forTest();
      cache.setCategories([const MedicineCategory(id: 1, nama: 'Obat Bebas')]);
      cache.setRecommendations([_med(2, 'Ibuprofen 400 mg')]);
      cache.setCatalog(
        PaginatedMedicines(
          items: [_med(1, 'Paracetamol 500 mg')],
          currentPage: 1,
          lastPage: 1,
          total: 1,
        ),
      );
      cache.setUserMeta(username: 'ilham', unreadNotifCount: 3);

      cache.clearAll();

      expect(cache.getStaleCategories(), isNull);
      expect(cache.getStaleRecommendations(), isNull);
      expect(cache.getStaleCatalog(), isNull);
      expect(cache.getStaleUserMeta(), isNull);
    });

    test('evicts oldest search entries beyond maxSearchEntries', () {
      final cache = HomeCacheService.forTest();
      for (var i = 1; i <= HomeCacheService.maxSearchEntries + 3; i++) {
        cache.setCatalog(
          PaginatedMedicines(
            items: [_med(i, 'Obat $i')],
            currentPage: 1,
            lastPage: 1,
            total: 1,
          ),
          search: 'query$i',
        );
      }

      expect(cache.searchCacheCount, HomeCacheService.maxSearchEntries);
      expect(cache.getStaleCatalog(search: 'query1'), isNull);
      expect(cache.getStaleCatalog(search: 'query2'), isNull);
      expect(cache.getStaleCatalog(search: 'query3'), isNull);
      expect(cache.getStaleCatalog(search: 'query4')?.items.first.id, 4);
    });
  });
}
