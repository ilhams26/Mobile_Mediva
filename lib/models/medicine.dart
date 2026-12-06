import '../config/api_config.dart';

/// Model data obat dari API `/katalog/obats`.
class Medicine {
  final int id;
  final String nama;
  final String? deskripsi;
  final double harga;
  final String jenis;
  final String? foto;
  final int stokTotal;
  final int? categoryId;
  final String? kategoriNama;

  const Medicine({
    required this.id,
    required this.nama,
    this.deskripsi,
    required this.harga,
    required this.jenis,
    this.foto,
    required this.stokTotal,
    this.categoryId,
    this.kategoriNama,
  });

  /// URL foto obat yang sudah dinormalisasi (tidak menggabungkan storageUrl jika sudah absolut).
  String? get fotoUrl => ApiConfig.resolveImageUrl(foto);

  /// Apakah obat ini termasuk obat keras yang membutuhkan resep.
  bool get isObatKeras => jenis.toLowerCase() == 'keras';

  /// Apakah stok masih tersedia.
  bool get isAvailable => stokTotal > 0;

  factory Medicine.fromJson(Map<String, dynamic> json) {
    final kategoriMap = json['kategori'] is Map<String, dynamic>
        ? json['kategori'] as Map<String, dynamic>
        : null;
    final dynamic rawCategoryId =
        kategoriMap?['id'] ?? json['kategori_id'] ?? json['category_id'];

    return Medicine(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      nama: json['nama'] ?? 'Tanpa Nama',
      deskripsi: json['deskripsi'],
      harga: double.tryParse(json['harga'].toString()) ?? 0,
      jenis: json['jenis'] ?? 'biasa',
      foto: json['foto']?.toString(),
      stokTotal: int.tryParse(json['stok_total']?.toString() ?? '0') ?? 0,
      categoryId: rawCategoryId != null
          ? int.tryParse(rawCategoryId.toString())
          : null,
      kategoriNama:
          kategoriMap?['nama']?.toString() ?? json['kategori_nama']?.toString(),
    );
  }

  /// Konversi ke Map untuk kebutuhan penyimpanan lokal (keranjang).
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nama': nama,
      'deskripsi': deskripsi,
      'harga': harga,
      'jenis': jenis,
      'foto': foto,
      'stok_total': stokTotal,
      'category_id': categoryId,
      'kategori_id': categoryId,
      'kategori_nama': kategoriNama,
    };
  }
}
