import 'package:material_ui/material_ui.dart';

import '../config/api_config.dart';
import '../models/medicine.dart';
import '../services/cart_service.dart';
import '../utils/currency_formatter.dart';
import '../widgets/shimmer_skeleton.dart';
import 'upload_resep_screen.dart';

class ObatDetailScreen extends StatelessWidget {
  final Medicine obat;

  const ObatDetailScreen({super.key, required this.obat});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final imageUrl = obat.fotoUrl;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Detail Obat",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              height: 250,
              color: isDark ? const Color(0xFF2C2C2C) : Colors.grey.shade200,
              child: imageUrl != null
                  ? Image.network(
                      imageUrl,
                      headers: ApiConfig.imageHeaders,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return const ImageShimmerBox();
                      },
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.medication_liquid,
                        size: 100,
                        color: Colors.grey,
                      ),
                    )
                  : const Icon(
                      Icons.medication_liquid,
                      size: 100,
                      color: Colors.grey,
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (obat.isObatKeras)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        "K",
                        style: TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),

                  Text(
                    obat.nama,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (obat.kategoriNama != null &&
                      obat.kategoriNama!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      obat.kategoriNama!,
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Rp ${formatRupiah(obat.harga)}",
                        style: TextStyle(
                          fontSize: 22,
                          color: colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      // INFO STOK TAMPIL DI SINI
                      Text(
                        "Stok: ${obat.stokTotal}",
                        style: TextStyle(
                          fontSize: 16,
                          color: obat.isAvailable ? Colors.green : Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    "Deskripsi Obat:",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    obat.deskripsi ?? "Tidak ada deskripsi obat.",
                    style: const TextStyle(color: Colors.grey, height: 1.5),
                  ),

                  if (obat.isObatKeras) ...[
                    const SizedBox(height: 20),
                    const Text(
                      "Peringatan:",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.red,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      "Ini adalah obat keras. Anda wajib melampirkan resep dokter untuk membeli.",
                      style: TextStyle(color: Colors.grey, height: 1.5),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: obat.isObatKeras
                ? Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            try {
                              await CartService.addToCart(obat);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      "${obat.nama} masuk keranjang dalam kondisi terkunci. Unggah resep untuk validasi staf.",
                                    ),
                                    backgroundColor: Colors.orange.shade800,
                                  ),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      "Gagal memasukkan ke keranjang",
                                    ),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            }
                          },
                          icon: const Icon(Icons.lock_outline, size: 18),
                          label: const Text(
                            "Tambah Keranjang",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            await CartService.addToCart(obat);
                            if (!context.mounted) return;
                            final resepId = await Navigator.push<int?>(
                              context,
                              MaterialPageRoute(
                                builder: (context) => UploadResepScreen(
                                  obat: obat,
                                  obatId: obat.id.toString(),
                                  namaObat: obat.nama,
                                  returnResepId: true,
                                ),
                              ),
                            );
                            if (resepId != null) {
                              await CartService.ensureItemWithResep(
                                obat,
                                resepId,
                              );
                            }
                          },
                          icon: const Icon(Icons.document_scanner, size: 18),
                          label: const Text(
                            "Upload Resep",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  )
                : ElevatedButton.icon(
                    onPressed: () async {
                      try {
                        await CartService.addToCart(obat);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text("${obat.nama} masuk keranjang!"),
                              backgroundColor: Colors.green,
                            ),
                          );
                          Navigator.pop(context); // Balik ke Home
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text("Gagal memasukkan ke keranjang"),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.shopping_cart),
                    label: const Text(
                      "Tambah ke Keranjang",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colorScheme.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
