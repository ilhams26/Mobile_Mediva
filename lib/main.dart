import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'config/app_theme.dart';
import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';

/// Mengaktifkan gestur klik-tahan-geser (drag-to-scroll) menggunakan mouse/trackpad
/// pada Chrome Web & Desktop selain sentuhan layar di mobile.
class MedivaScrollBehavior extends MaterialScrollBehavior {
  const MedivaScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.initialShowOnboarding});

  final bool? initialShowOnboarding;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, ThemeMode currentMode, __) {
        return MaterialApp(
          title: 'Mediva',
          debugShowCheckedModeBanner: false,
          scrollBehavior: const MedivaScrollBehavior(),
          themeMode: currentMode,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: _AppStartGate(initialShowOnboarding: initialShowOnboarding),
        );
      },
    );
  }
}

class _AppStartGate extends StatefulWidget {
  const _AppStartGate({this.initialShowOnboarding});

  final bool? initialShowOnboarding;

  @override
  State<_AppStartGate> createState() => _AppStartGateState();
}

class _AppStartGateState extends State<_AppStartGate> {
  bool? _showOnboarding;

  @override
  void initState() {
    super.initState();
    if (widget.initialShowOnboarding != null) {
      _showOnboarding = widget.initialShowOnboarding;
    } else {
      _resolveStartScreen();
    }
  }

  Future<void> _resolveStartScreen() async {
    final bool hasSeen = await OnboardingStorage.hasSeen();
    if (!mounted) return;
    setState(() {
      _showOnboarding = !hasSeen;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showOnboarding == null) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Scaffold(
        backgroundColor: isDark ? AppColors.darkScaffold : AppColors.background,
        body: Center(
          child: Image.asset(
            'assets/images/Logo_Mediva.png',
            height: 48,
            fit: BoxFit.contain,
          ),
        ),
      );
    }

    return _showOnboarding! ? const OnboardingScreen() : const LoginScreen();
  }
}
