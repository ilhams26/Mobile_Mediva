import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mediva/main.dart';
import 'package:mediva/screens/login_screen.dart';
import 'package:mediva/screens/main_screen.dart';
import 'package:mediva/utils/error_message_helper.dart';
import 'package:mediva/widgets/captcha_widget.dart';
import 'package:mediva/widgets/mediva_robot_2d.dart';

void main() {
  testWidgets(
    'Onboarding renders Mediva logo, 2D robot, transitions across slides, and opens Login',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(600, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MyApp(initialShowOnboarding: true));
      await tester.pump(const Duration(milliseconds: 100));

      // Slide 1 tampil beserta Robot Mediva 2D & tombol Lewati / Lanjut
      expect(find.byType(MedivaRobot2D), findsOneWidget);
      expect(find.text('ASISTEN AI 24/7'), findsOneWidget);
      expect(find.text('Lewati'), findsOneWidget);
      expect(find.text('Lanjut'), findsOneWidget);

      // Lanjut ke Slide 2 via tombol Lanjut
      await tester.tap(find.text('Lanjut'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 650));
      expect(find.text('RESEP TERVERIFIKASI'), findsOneWidget);

      // Lanjut ke Slide 3 via gestur swipe pada PageView
      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 650));
      expect(find.text('APOTEK MODERN'), findsOneWidget);
      expect(find.text('Mulai Sekarang'), findsOneWidget);

      // Klik Mulai Sekarang -> navigasi ke LoginScreen
      await tester.tap(find.text('Mulai Sekarang'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(LoginScreen), findsOneWidget);
    },
  );

  testWidgets('Onboarding renders cleanly on compact 360x640 phone screen', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp(initialShowOnboarding: true));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(MedivaRobot2D), findsOneWidget);
    expect(find.text('Lanjut'), findsOneWidget);

    await tester.tap(find.text('Lanjut'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    expect(find.text('RESEP TERVERIFIKASI'), findsOneWidget);

    await tester.tap(find.text('Lanjut'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    expect(find.text('Mulai Sekarang'), findsOneWidget);
  });

  test('ErrorMessageHelper normalizes English exceptions to Indonesian', () {
    expect(
      ErrorMessageHelper.normalize('Too Many Attempts.', statusCode: 429),
      'Terlalu banyak percobaan. Silakan coba lagi nanti.',
    );
    expect(
      ErrorMessageHelper.normalize('Unauthenticated.', statusCode: 401),
      'Sesi Anda telah berakhir. Silakan masuk kembali.',
    );
    expect(
      ErrorMessageHelper.fromException(Exception('SocketException: Failed host lookup')),
      'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
    );
  });

  testWidgets('CaptchaWidget converts lowercase input directly to uppercase', (
    WidgetTester tester,
  ) async {
    final controller = CaptchaController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: CaptchaWidget(controller: controller),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'ab3x9k');
    await tester.pump();

    expect(controller.inputController.text, 'AB3X9K');
  });

  testWidgets('MainScreen has 4 bottom nav tabs with Keranjang and MedivaRobotAvatar FAB', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await tester.pump(const Duration(milliseconds: 100));

    final nav = tester.widget<BottomNavigationBar>(
      find.byType(BottomNavigationBar),
    );
    expect(nav.items.map((item) => item.label).toList(), [
      'Beranda',
      'Keranjang',
      'Pesanan',
      'Profil',
    ]);

    expect(find.byType(MedivaRobotAvatar), findsOneWidget);
    expect(find.text('🤖'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.shopping_cart_outlined),
      ),
      findsNothing,
    );
  });
}
