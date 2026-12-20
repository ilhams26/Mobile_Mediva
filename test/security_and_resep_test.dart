import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:mediva/config/api_config.dart';
import 'package:mediva/models/order.dart';
import 'package:mediva/models/resep_item.dart';
import 'package:mediva/screens/upload_resep_screen.dart';
import 'package:mediva/widgets/protected_resep_image.dart';

void main() {
  // 1x1 PNG transparan valid untuk menguji render Image.memory.
  final Uint8List validPngBytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );

  group('ApiConfig & Model Protected Resep URL', () {
    test('resepPhotoUrl builds protected Sanctum endpoint URL', () {
      expect(
        ApiConfig.resepPhotoUrl(42),
        '${ApiConfig.host}/api/resep/42/foto',
      );
    });

    test('resolveImageUrl keeps /api/ paths under host origin (never /storage/)', () {
      expect(
        ApiConfig.resolveImageUrl('/api/resep/5/foto'),
        '${ApiConfig.host}/api/resep/5/foto',
      );
      expect(
        ApiConfig.resolveImageUrl('http://localhost:8000/api/resep/5/foto'),
        '${ApiConfig.host}/api/resep/5/foto',
      );
      expect(
        ApiConfig.resolveImageUrl('storage/obat/paracetamol.png'),
        '${ApiConfig.host}/storage/obat/paracetamol.png',
      );
    });

    test('ResepItem and ResepDetail parse protected foto_resep endpoints accurately', () {
      final item = ResepItem.fromJson({
        'id': 7,
        'status': 'menunggu_validasi',
        'foto_resep': 'http://localhost:8000/api/resep/7/foto',
      });
      final detail = ResepDetail.fromJson({
        'id': 7,
        'status': 'disetujui',
        'foto_resep': '/api/resep/7/foto',
      });

      expect(item.fotoResep, '${ApiConfig.host}/api/resep/7/foto');
      expect(detail.fotoResep, '${ApiConfig.host}/api/resep/7/foto');
    });
  });

  group('ProtectedResepImage widget states', () {
    testWidgets('shows loading state while fetch is pending then renders image', (
      WidgetTester tester,
    ) async {
      final completer = Completer<http.Response>();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProtectedResepImage(
              resepId: 10,
              fetcher: (_) => completer.future,
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Memuat foto resep...'), findsOneWidget);

      completer.complete(
        http.Response.bytes(
          validPngBytes,
          200,
          headers: {'content-type': 'image/png'},
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('shows unauthorized state on HTTP 401 and 403', (
      WidgetTester tester,
    ) async {
      for (final statusCode in [401, 403]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ProtectedResepImage(
                resepId: statusCode,
                fetcher: (_) async => http.Response('Forbidden', statusCode),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.lock_outline), findsOneWidget);
        expect(
          find.text(
            'Akses ditolak. Anda tidak memiliki izin melihat foto resep ini.',
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('shows error state with working retry button', (
      WidgetTester tester,
    ) async {
      var attempts = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProtectedResepImage(
              resepId: 15,
              fetcher: (_) async {
                attempts++;
                if (attempts == 1) {
                  return http.Response('Not Found', 404);
                }
                return http.Response.bytes(
                  validPngBytes,
                  200,
                  headers: {'content-type': 'image/png'},
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Foto resep gagal dimuat.'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.byType(Image), findsOneWidget);
    });
  });

  group('UploadResepScreen camera & gallery controls', () {
    testWidgets('renders Kamera and Galeri buttons side-by-side in a Row', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: UploadResepScreen(
            obatId: '3',
            namaObat: 'Amoxicillin 500 mg',
          ),
        ),
      );

      final cameraLabel = find.text('Kamera');
      final galleryLabel = find.text('Galeri');

      expect(cameraLabel, findsOneWidget);
      expect(galleryLabel, findsOneWidget);
      expect(find.byIcon(Icons.camera_alt), findsOneWidget);
      expect(find.byIcon(Icons.photo_library), findsOneWidget);

      final cameraButton = find.ancestor(
        of: cameraLabel,
        matching: find.byType(OutlinedButton),
      );
      final galleryButton = find.ancestor(
        of: galleryLabel,
        matching: find.byType(OutlinedButton),
      );
      final cameraRow = find.ancestor(
        of: cameraButton,
        matching: find.byType(Row),
      );
      final galleryRow = find.ancestor(
        of: galleryButton,
        matching: find.byType(Row),
      );

      expect(cameraRow, findsOneWidget);
      expect(galleryRow, findsOneWidget);
      expect(
        tester.widget<Row>(cameraRow),
        same(tester.widget<Row>(galleryRow)),
      );
    });
  });
}
