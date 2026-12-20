import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mediva/models/cart_item.dart';
import 'package:mediva/models/medicine.dart';
import 'package:mediva/models/resep_item.dart';
import 'package:mediva/screens/cart_screen.dart';
import 'package:mediva/screens/notification_screen.dart';
import 'package:mediva/services/api_service.dart';
import 'package:mediva/services/cart_service.dart';
import 'package:mediva/services/http_client.dart';
import 'package:mediva/services/prescription_lock_resolver.dart';

void main() {
  tearDown(() {
    HttpClient.clientOverride = null;
  });

  Medicine buildObatBiasa() => const Medicine(
        id: 101,
        nama: 'Paracetamol 500mg',
        harga: 10000,
        jenis: 'biasa',
        stokTotal: 20,
      );

  Medicine buildObatKerasA() => const Medicine(
        id: 201,
        nama: 'Amoxicillin 500mg',
        harga: 25000,
        jenis: 'keras',
        stokTotal: 15,
      );

  Medicine buildObatKerasB() => const Medicine(
        id: 202,
        nama: 'Cefixime 200mg',
        harga: 40000,
        jenis: 'keras',
        stokTotal: 10,
      );

  group('CartService & PrescriptionLockResolver', () {
    test('obat biasa dan obat keras sama-sama dapat masuk keranjang, obat keras default tidak terpilih', () async {
      SharedPreferences.setMockInitialValues({});

      await CartService.addToCart(buildObatBiasa());
      await CartService.addToCart(buildObatKerasA());

      final items = await CartService.getCart();
      expect(items.length, 2);

      final biasa = items.firstWhere((e) => e.id == 101);
      final keras = items.firstWhere((e) => e.id == 201);

      expect(biasa.selected, isTrue);
      expect(biasa.isObatKeras, isFalse);

      expect(keras.nama, 'Amoxicillin 500mg');
      expect(keras.harga, 25000);
      expect(keras.qty, 1);
      expect(keras.jenis, 'keras');
      expect(keras.isObatKeras, isTrue);
      expect(keras.selected, isFalse);
    });

    test('resolver menjaga status terkunci untuk pending, ditolak, resep obat lain, dan resep sudah terpakai', () {
      final itemA = CartItem(
        id: 201,
        nama: 'Amoxicillin 500mg',
        harga: 25000,
        jenis: 'keras',
        qty: 1,
        stokTotal: 15,
        selected: false,
      );

      // Tanpa resep -> terkunci (needsUpload)
      final noRx = PrescriptionLockResolver.resolve(itemA, const []);
      expect(noRx.isLocked, isTrue);
      expect(noRx.state, PrescriptionLockState.needsUpload);

      // Resep menunggu validasi -> tetap terkunci
      final pendingRx = PrescriptionLockResolver.resolve(itemA, const [
        ResepItem(id: 10, obatId: 201, status: 'menunggu_validasi'),
      ]);
      expect(pendingRx.isLocked, isTrue);
      expect(pendingRx.state, PrescriptionLockState.pendingValidation);

      // Resep ditolak -> tetap terkunci
      final rejectedRx = PrescriptionLockResolver.resolve(itemA, const [
        ResepItem(id: 11, obatId: 201, status: 'ditolak'),
      ]);
      expect(rejectedRx.isLocked, isTrue);
      expect(rejectedRx.state, PrescriptionLockState.rejected);

      // Resep disetujui tapi untuk obat keras BERBEDA (202) -> tidak boleh membuka obat 201
      final wrongDrugRx = PrescriptionLockResolver.resolve(itemA, const [
        ResepItem(id: 12, obatId: 202, status: 'disetujui'),
      ]);
      expect(wrongDrugRx.isLocked, isTrue);
      expect(wrongDrugRx.state, PrescriptionLockState.needsUpload);

      // Resep disetujui tapi tanpa obatId -> tidak boleh membuka obat keras manapun
      final noObatIdRx = PrescriptionLockResolver.resolve(itemA, const [
        ResepItem(id: 13, obatId: null, status: 'disetujui'),
      ]);
      expect(noObatIdRx.isLocked, isTrue);

      // Resep disetujui tapi sudah dipakai pada order aktif -> tidak boleh membuka lagi
      final usedRx = PrescriptionLockResolver.resolve(itemA, const [
        ResepItem(
          id: 14,
          obatId: 201,
          status: 'disetujui',
          orderId: 500,
          orderStatus: 'diproses',
          isUsed: true,
        ),
      ]);
      expect(usedRx.isLocked, isTrue);

      // Resep disetujui, cocok obatId 201, belum dipakai -> UNLOCKED
      final validRx = PrescriptionLockResolver.resolve(itemA, const [
        ResepItem(id: 15, obatId: 201, status: 'disetujui', isUsed: false),
      ]);
      expect(validRx.isLocked, isFalse);
      expect(validRx.isUnlocked, isTrue);
      expect(validRx.matchedResep?.id, 15);
    });
  });

  group('Upload Resep & Backend Contract', () {
    test('uploadPrescription mengirim obat_id ke POST /api/resep dan menautkan ke keranjang', () async {
      SharedPreferences.setMockInitialValues({'mediva_token': 'token-buyer'});
      String? capturedBody;

      HttpClient.clientOverride = MockClient.streaming((
        http.BaseRequest request,
        http.ByteStream bodyStream,
      ) async {
        expect(request.method, 'POST');
        expect(request.url.path, endsWith('/resep'));
        final rawBytes = await bodyStream.toBytes();
        capturedBody = latin1.decode(rawBytes);
        final payload = utf8.encode(
          json.encode({
            'data': {
              'id': 77,
              'obat_id': 201,
              'status': 'menunggu_validasi',
              'is_used': false,
            },
          }),
        );
        return http.StreamedResponse(Stream.value(payload), 201);
      });

      final uploadRes = await ApiService.uploadPrescription(
        bytes: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
        filename: 'resep_amox.png',
        obatId: 201,
      );

      expect(uploadRes.success, isTrue);
      expect(uploadRes.data?['id'], 77);
      expect(capturedBody, contains('name="obat_id"'));
      expect(capturedBody, contains('201'));

      await CartService.ensureItemWithResep(buildObatKerasA(), 77);
      final cart = await CartService.getCart();
      expect(cart.length, 1);
      expect(cart.first.id, 201);
      expect(cart.first.resepId, 77);
      expect(cart.first.selected, isFalse);
    });
  });

  group('CartScreen LOCK/UNLOCK & Notification-to-Cart Journey', () {
    testWidgets('obat keras terkunci di keranjang, pending dan ditolak tidak membuka kunci, checkout diblokir', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'mediva_token': 'token-buyer',
        // Simulasikan upaya manipulasi lokal mengubah selected menjadi true
        'mediva_cart': [
          json.encode({
            'id': 201,
            'nama': 'Amoxicillin 500mg',
            'harga': 25000.0,
            'jenis': 'keras',
            'qty': 1,
            'stok_total': 15,
            'selected': true,
          }),
        ],
      });

      HttpClient.clientOverride = MockClient((http.Request request) async {
        if (request.url.path.endsWith('/resep')) {
          return http.Response(
            json.encode({
              'data': [
                {
                  'id': 31,
                  'obat_id': 201,
                  'status': 'menunggu_validasi',
                  'is_used': false,
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      await tester.pumpWidget(
        const MaterialApp(home: CartScreen(showBackButton: false)),
      );
      await tester.pumpAndSettle();

      // Status terkunci menunggu validasi tampil dan tombol Checkout nonaktif
      expect(find.text('Terkunci · Menunggu Validasi'), findsOneWidget);
      expect(find.byIcon(Icons.lock), findsAtLeastNWidgets(1));

      final checkoutBtn = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Checkout'),
      );
      expect(checkoutBtn.onPressed, isNull);

      // Menekan kartu item terkunci tidak mengaktifkan checkout
      await tester.tap(find.text('Amoxicillin 500mg'));
      await tester.pump();
      final checkoutBtnAfterTap = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Checkout'),
      );
      expect(checkoutBtnAfterTap.onPressed, isNull);
    });

    testWidgets('resep ditolak atau milik pengguna lain tidak membuka kunci produk terkait', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({'mediva_token': 'token-buyer'});
      await CartService.addToCart(buildObatKerasA());

      HttpClient.clientOverride = MockClient((http.Request request) async {
        if (request.url.path.endsWith('/resep/999')) {
          // Simulasikan resep milik akun lain -> Backend tolak 403
          return http.Response(
            json.encode({'status': 'error', 'message': 'Akses ditolak'}),
            403,
          );
        }
        if (request.url.path.endsWith('/resep')) {
          return http.Response(
            json.encode({
              'data': [
                {
                  'id': 40,
                  'obat_id': 201,
                  'status': 'ditolak',
                  'is_used': false,
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: CartScreen(
            showBackButton: false,
            targetObatId: 201,
            targetResepId: 999,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Terkunci · Resep Ditolak'), findsOneWidget);
      expect(find.textContaining('tidak ditemukan atau bukan milik akun Anda'), findsOneWidget);
      final checkoutBtn = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Checkout'),
      );
      expect(checkoutBtn.onPressed, isNull);
    });

    testWidgets('tap notifikasi persetujuan -> mark read -> buka keranjang -> verifikasi backend -> unlock -> checkout', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({'mediva_token': 'token-buyer'});
      await CartService.addToCart(buildObatKerasA());
      await CartService.addToCart(buildObatKerasB());

      bool markedAsRead = false;
      bool fetchedSpecificResep = false;
      Map<String, dynamic>? checkoutPayload;

      HttpClient.clientOverride = MockClient((http.Request request) async {
        if (request.method == 'GET' && request.url.path.endsWith('/notifications')) {
          return http.Response(
            json.encode({
              'status': 'success',
              'data': {
                'data': [
                  {
                    'id': 501,
                    'title': 'Resep Anda Telah Disetujui',
                    'message':
                        'Resep untuk Amoxicillin 500mg telah disetujui oleh staf Mediva. Silakan buka keranjang untuk melanjutkan checkout.',
                    'tipe': 'resep_disetujui',
                    'reference_id': 88,
                    'resep_id': 88,
                    'obat_id': 201,
                    'obat_nama': 'Amoxicillin 500mg',
                    'is_read': false,
                  },
                ],
              },
            }),
            200,
          );
        }

        if (request.method == 'PATCH' &&
            request.url.path.endsWith('/notifications/501/read')) {
          markedAsRead = true;
          return http.Response(
            json.encode({'status': 'success', 'data': {'id': 501, 'is_read': true}}),
            200,
          );
        }

        if (request.method == 'GET' && request.url.path.endsWith('/resep/88')) {
          fetchedSpecificResep = true;
          return http.Response(
            json.encode({
              'data': {
                'id': 88,
                'obat_id': 201,
                'obat': {'id': 201, 'nama': 'Amoxicillin 500mg', 'jenis': 'keras'},
                'status': 'disetujui',
                'is_used': false,
              },
            }),
            200,
          );
        }

        if (request.method == 'GET' && request.url.path.endsWith('/resep')) {
          return http.Response(
            json.encode({
              'data': [
                {
                  'id': 88,
                  'obat_id': 201,
                  'obat': {'id': 201, 'nama': 'Amoxicillin 500mg', 'jenis': 'keras'},
                  'status': 'disetujui',
                  'is_used': false,
                },
              ],
            }),
            200,
          );
        }

        if (request.method == 'POST' && request.url.path.endsWith('/orders')) {
          checkoutPayload = json.decode(request.body) as Map<String, dynamic>;
          return http.Response(
            json.encode({
              'status': 'success',
              'message': 'Order berhasil dibuat.',
              'data': {
                'id': 901,
                'order_code': 'ORD-20261221-901',
                'order_source': 'mobile',
                'metode_pembayaran': 'cash',
                'total_harga': 25000,
                'status': 'diproses',
                'payment_status': 'unpaid',
                'items': [],
              },
            }),
            201,
          );
        }

        return http.Response('{}', 404);
      });

      await tester.pumpWidget(const MaterialApp(home: NotificationScreen()));
      await tester.pumpAndSettle();

      // Tap notifikasi persetujuan resep
      expect(find.text('Resep Anda Telah Disetujui'), findsOneWidget);
      await tester.tap(find.text('Resep Anda Telah Disetujui'));
      await tester.pumpAndSettle();

      // 1. Notifikasi ditandai sudah dibaca & navigasi langsung ke CartScreen
      expect(markedAsRead, isTrue);
      expect(fetchedSpecificResep, isTrue);
      expect(find.byType(CartScreen), findsOneWidget);

      // 2. Obat keras A (201) terbuka dan terpilih, sedangkan Obat keras B (202) TETAP terkunci!
      expect(find.text('Resep Disetujui'), findsOneWidget);
      expect(find.text('Terkunci · Perlu Resep'), findsOneWidget);
      expect(find.byIcon(Icons.lock_open), findsAtLeastNWidgets(1));

      // 3. Tekan Checkout -> pilih Tunai -> Buat Pesanan
      await tester.tap(find.widgetWithText(ElevatedButton, 'Checkout'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Resep #88 (Disetujui)'), findsOneWidget);

      await tester.tap(find.text('Tunai di Apotek'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Buat Pesanan'));
      await tester.pumpAndSettle();

      // 4. Verifikasi payload POST /orders hanya mengirim obat keras A (201) + resep_id 88
      expect(checkoutPayload, isNotNull);
      expect(checkoutPayload!['resep_id'], 88);
      expect(checkoutPayload!['resep_ids'], [88]);
      final itemsSent = checkoutPayload!['items'] as List<dynamic>;
      expect(itemsSent.length, 1);
      expect((itemsSent.first as Map<String, dynamic>)['obat_id'], 201);
    });

    testWidgets('produk biasa tetap dapat checkout tanpa resep', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({'mediva_token': 'token-buyer'});
      await CartService.addToCart(buildObatBiasa());

      Map<String, dynamic>? checkoutPayload;
      HttpClient.clientOverride = MockClient((http.Request request) async {
        if (request.method == 'POST' && request.url.path.endsWith('/orders')) {
          checkoutPayload = json.decode(request.body) as Map<String, dynamic>;
          return http.Response(
            json.encode({
              'status': 'success',
              'message': 'Order berhasil dibuat.',
              'data': {
                'id': 902,
                'order_code': 'ORD-20261221-902',
                'order_source': 'mobile',
                'metode_pembayaran': 'cash',
                'total_harga': 10000,
                'status': 'diproses',
                'payment_status': 'unpaid',
                'items': [],
              },
            }),
            201,
          );
        }
        return http.Response('{}', 404);
      });

      await tester.pumpWidget(
        const MaterialApp(home: CartScreen(showBackButton: false)),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.lock), findsNothing);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Checkout'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tunai di Apotek'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Buat Pesanan'));
      await tester.pumpAndSettle();

      expect(checkoutPayload, isNotNull);
      expect(checkoutPayload!.containsKey('resep_id'), isFalse);
      expect(checkoutPayload!.containsKey('resep_ids'), isFalse);
      final itemsSent = checkoutPayload!['items'] as List<dynamic>;
      expect((itemsSent.first as Map<String, dynamic>)['obat_id'], 101);
    });
  });
}
