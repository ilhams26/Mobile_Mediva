/// Model data kategori obat dari API `/katalog/kategoris`.
class MedicineCategory {
  final int id;
  final String nama;

  const MedicineCategory({
    required this.id,
    required this.nama,
  });

  factory MedicineCategory.fromJson(Map<String, dynamic> json) {
    return MedicineCategory(
      id: json['id'] is int ? json['id'] as int : int.parse(json['id'].toString()),
      nama: json['nama']?.toString() ?? 'Tanpa Kategori',
    );
  }
}
