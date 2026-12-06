// Model item keranjang yang disimpan secara lokal di SharedPreferences.
class CartItem {
  final int id;
  final String nama;
  final double harga;
  final String jenis;
  int qty;
  final int stokTotal;
  bool selected;

  CartItem({
    required this.id,
    required this.nama,
    required this.harga,
    this.jenis = 'biasa',
    this.qty = 1,
    this.stokTotal = 999,
    this.selected = true,
  });

  bool get isObatKeras => jenis.toLowerCase() == 'keras';

  double get subtotal => harga * qty;

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      nama: json['nama'] ?? 'Tanpa Nama',
      harga: double.tryParse(json['harga'].toString()) ?? 0,
      jenis: json['jenis']?.toString() ?? 'biasa',
      qty: int.tryParse(json['qty'].toString()) ?? 1,
      stokTotal: int.tryParse(json['stok_total'].toString()) ?? 999,
      selected: json['selected'] ?? true,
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
    };
  }

  /// Konversi ke format yang diharapkan Laravel saat checkout.
  Map<String, dynamic> toCheckoutPayload() {
    return {'obat_id': id, 'qty': qty};
  }
}
