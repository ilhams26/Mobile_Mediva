import '../models/medicine.dart';

/// Hasil pagination katalog obat dari `GET /api/katalog/obats`.
class PaginatedMedicines {
  final List<Medicine> items;
  final int currentPage;
  final int lastPage;
  final int total;

  const PaginatedMedicines({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  bool get hasMore => currentPage < lastPage;
}
