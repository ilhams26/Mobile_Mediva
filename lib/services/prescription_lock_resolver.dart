import '../models/cart_item.dart';
import '../models/resep_item.dart';

/// Status kunci obat keras pada keranjang yang dihitung dari data resep Backend.
enum PrescriptionLockState {
  /// Obat biasa (tidak memerlukan resep).
  notRequired,

  /// Obat keras belum memiliki resep aktif yang diunggah.
  needsUpload,

  /// Resep sudah diunggah dan menunggu validasi staf.
  pendingValidation,

  /// Resep terkait obat ini ditolak oleh staf.
  rejected,

  /// Resep milik pengguna untuk obat ini telah diverifikasi `disetujui` oleh Backend
  /// dan belum dipakai pada pesanan aktif lainnya.
  unlocked,
}

class CartItemPrescriptionStatus {
  final PrescriptionLockState state;
  final ResepItem? matchedResep;

  const CartItemPrescriptionStatus({
    required this.state,
    this.matchedResep,
  });

  bool get isLocked =>
      state == PrescriptionLockState.needsUpload ||
      state == PrescriptionLockState.pendingValidation ||
      state == PrescriptionLockState.rejected;

  bool get isUnlocked => state == PrescriptionLockState.unlocked;

  bool get canCheckout =>
      state == PrescriptionLockState.notRequired ||
      state == PrescriptionLockState.unlocked;

  String get badgeLabel {
    switch (state) {
      case PrescriptionLockState.notRequired:
        return '';
      case PrescriptionLockState.unlocked:
        return 'Resep Disetujui';
      case PrescriptionLockState.pendingValidation:
        return 'Terkunci · Menunggu Validasi';
      case PrescriptionLockState.rejected:
        return 'Terkunci · Resep Ditolak';
      case PrescriptionLockState.needsUpload:
        return 'Terkunci · Perlu Resep';
    }
  }

  String get description {
    switch (state) {
      case PrescriptionLockState.notRequired:
        return '';
      case PrescriptionLockState.unlocked:
        final id = matchedResep?.id;
        return id != null
            ? 'Resep #$id telah disetujui staf. Produk siap dipilih untuk checkout.'
            : 'Resep telah disetujui staf. Produk siap dipilih untuk checkout.';
      case PrescriptionLockState.pendingValidation:
        final id = matchedResep?.id;
        return id != null
            ? 'Resep #$id sedang diperiksa oleh staf Mediva. Produk akan terbuka setelah disetujui.'
            : 'Resep Anda sedang diperiksa oleh staf Mediva. Produk akan terbuka setelah disetujui.';
      case PrescriptionLockState.rejected:
        return 'Resep sebelumnya ditolak staf. Silakan unggah ulang resep dokter yang valid.';
      case PrescriptionLockState.needsUpload:
        return 'Obat keras membutuhkan resep dokter yang divalidasi staf sebelum checkout.';
    }
  }
}

/// Resolver murni (pure logic) yang menentukan status LOCK/UNLOCK keranjang
/// berdasarkan daftar resep yang telah diverifikasi langsung dari Backend.
class PrescriptionLockResolver {
  PrescriptionLockResolver._();

  static CartItemPrescriptionStatus resolve(
    CartItem item,
    List<ResepItem> verifiedBackendReseps,
  ) {
    if (!item.isObatKeras) {
      return const CartItemPrescriptionStatus(
        state: PrescriptionLockState.notRequired,
      );
    }

    // Hanya resep yang cocok tepat dengan `item.id` dan belum dipakai pada order aktif.
    final matchingReseps = verifiedBackendReseps
        .where(
          (r) =>
              r.obatId != null &&
              r.obatId == item.id &&
              !r.isUsedInActiveOrder,
        )
        .toList();

    for (final resep in matchingReseps) {
      if (resep.isApproved) {
        return CartItemPrescriptionStatus(
          state: PrescriptionLockState.unlocked,
          matchedResep: resep,
        );
      }
    }

    for (final resep in matchingReseps) {
      if (resep.isPending) {
        return CartItemPrescriptionStatus(
          state: PrescriptionLockState.pendingValidation,
          matchedResep: resep,
        );
      }
    }

    for (final resep in matchingReseps) {
      if (resep.isRejected) {
        return CartItemPrescriptionStatus(
          state: PrescriptionLockState.rejected,
          matchedResep: resep,
        );
      }
    }

    return const CartItemPrescriptionStatus(
      state: PrescriptionLockState.needsUpload,
    );
  }
}
