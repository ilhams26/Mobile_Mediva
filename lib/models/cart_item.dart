// Model item keranjang yang disimpan secara lokal di SharedPreferences.
// Catatan keamanan: Status unlock obat keras TIDAK disimpan di sini dan selalu
// diverifikasi ulang terhadap data resep terbaru dari Backend.
class CartItem {
  final int id;
  final String nama;
  final double harga;
  final String jenis;
  int qty;
  final int stokTotal;
  bool selected;
  int? resepId;

  CartItem({
    required this.id,
    required this.nama,
    required this.harga,
    this.jenis = 'biasa',
    this.qty = 1,
    this.stokTotal = 999,
    this.selected = true,
    this.resepId,
  });

  bool get isObatKeras => jenis.toLowerCase() == 'keras';

  double get subtotal => harga * qty;

  factory CartItem.fromJson(Map<String, dynamic> json) {
    final jenis = json['jenis']?.toString() ?? 'biasa';
    final isKeras = jenis.toLowerCase() == 'keras';

    return CartItem(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      nama: json['nama'] ?? 'Tanpa Nama',
      harga: double.tryParse(json['harga'].toString()) ?? 0,
      jenis: jenis,
      qty: int.tryParse(json['qty'].toString()) ?? 1,
      stokTotal: int.tryParse(json['stok_total'].toString()) ?? 999,
      // Obat keras tidak boleh otomatis terpilih sebelum diverifikasi Backend
      selected: isKeras ? false : (json['selected'] ?? true),
      resepId: json['resep_id'] != null
          ? int.tryParse(json['resep_id'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nama': nama,
      'harga': harga,
      'jenis': jenis,
      'qty': qty,
      'stok_total': stokTotal,
      'selected': selected,
      if (resepId != null) 'resep_id': resepId,
    };
  }

  /// Konversi ke format yang diharapkan Laravel saat checkout.
  Map<String, dynamic> toCheckoutPayload() {
    return {'obat_id': id, 'qty': qty};
  }
}
