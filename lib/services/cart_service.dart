import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../models/cart_item.dart';
import '../models/medicine.dart';

// Service untuk mengelola keranjang belanja di penyimpanan lokal.
class CartService {
  CartService._();

  /// Notifier jumlah total item di keranjang untuk badge real-time pada Bottom Navigation.
  static final ValueNotifier<int> cartCountNotifier = ValueNotifier<int>(0);

  static int _totalQuantity(List<CartItem> items) =>
      items.fold<int>(0, (sum, item) => sum + item.qty);

  // Tambah obat ke keranjang. Jika sudah ada, qty bertambah 1.
  // Obat keras otomatis masuk keranjang dalam keadaan tidak terpilih (terkunci)
  // sampai resep yang sesuai diverifikasi disetujui oleh Backend.
  static Future<void> addToCart(
    Medicine medicine, {
    int? resepId,
    int quantity = 1,
  }) async {
    final items = await getCart();
    final safeQty = quantity < 1 ? 1 : quantity;

    final index = items.indexWhere((item) => item.id == medicine.id);

    if (index != -1) {
      final targetQty = items[index].qty + safeQty;
      items[index].qty = medicine.stokTotal > 0
          ? targetQty.clamp(1, medicine.stokTotal)
          : targetQty;
      if (resepId != null) {
        items[index].resepId = resepId;
      }
    } else {
      final initialQty = medicine.stokTotal > 0
          ? safeQty.clamp(1, medicine.stokTotal)
          : 1;
      items.add(CartItem(
        id: medicine.id,
        nama: medicine.nama,
        harga: medicine.harga,
        jenis: medicine.jenis,
        qty: initialQty,
        stokTotal: medicine.stokTotal,
        selected: !medicine.isObatKeras,
        resepId: resepId,
      ));
    }

    await saveCart(items);
  }

  /// Pastikan obat keras ada di keranjang (jika belum ada, masukkan dengan qty 1)
  /// lalu tautkan referensi `resepId` yang baru diunggah. Item tetap terkunci sampai
  /// disetujui staf dan diverifikasi dari Backend.
  static Future<void> ensureItemWithResep(
    Medicine medicine,
    int resepId, {
    int quantity = 1,
  }) async {
    final items = await getCart();
    final safeQty = quantity < 1 ? 1 : quantity;
    final index = items.indexWhere((item) => item.id == medicine.id);

    if (index != -1) {
      items[index].resepId = resepId;
      if (items[index].isObatKeras) {
        items[index].selected = false;
      }
    } else {
      final initialQty = medicine.stokTotal > 0
          ? safeQty.clamp(1, medicine.stokTotal)
          : 1;
      items.add(CartItem(
        id: medicine.id,
        nama: medicine.nama,
        harga: medicine.harga,
        jenis: medicine.jenis,
        qty: initialQty,
        stokTotal: medicine.stokTotal,
        selected: !medicine.isObatKeras,
        resepId: resepId,
      ));
    }

    await saveCart(items);
  }

  /// Tautkan `resepId` yang baru diunggah ke item obat keras yang sudah ada di keranjang.
  static Future<void> attachResepToItem(int obatId, int resepId) async {
    final items = await getCart();
    final index = items.indexWhere((item) => item.id == obatId);
    if (index == -1) return;

    items[index].resepId = resepId;
    if (items[index].isObatKeras) {
      items[index].selected = false;
    }
    await saveCart(items);
  }

  // Tambah obat ke keranjang dari data mentah
  static Future<void> addToCartFromRaw(Map<String, dynamic> obat) async {
    final medicine = Medicine.fromJson(obat);
    await addToCart(medicine);
  }

  // Ambil semua item dari keranjang.
  static Future<List<CartItem>> getCart() async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> cartStringList =
        prefs.getStringList(ApiConfig.cartKey) ?? [];

    final List<CartItem> items = [];
    for (final str in cartStringList) {
      try {
        items.add(CartItem.fromJson(
          Map<String, dynamic>.from(json.decode(str)),
        ));
      } catch (e) {
        debugPrint('Error parsing cart item: $e');
      }
    }
    cartCountNotifier.value = _totalQuantity(items);
    return items;
  }

  // Simpan cart items ke penyimpanan lokal.
  static Future<void> saveCart(List<CartItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> encoded =
        items.map((e) => json.encode(e.toJson())).toList();
    await prefs.setStringList(ApiConfig.cartKey, encoded);
    cartCountNotifier.value = _totalQuantity(items);
  }

  // Hapus item tertentu berdasarkan ID
  static Future<void> removeItems(List<int> ids) async {
    final items = await getCart();
    items.removeWhere((item) => ids.contains(item.id));
    await saveCart(items);
  }

  /// Kosongkan keranjang
  static Future<void> clearCart() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(ApiConfig.cartKey);
    cartCountNotifier.value = 0;
  }
}
