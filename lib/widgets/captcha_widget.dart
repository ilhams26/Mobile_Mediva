import 'dart:math';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Controller state & validasi CAPTCHA client-side (selaras dengan Web `captchaUtils.js`).
class CaptchaController extends ChangeNotifier {
  static const String _chars = 'ACDEFGHJKMNPQRSTUVWXY346789';
  static const int codeLength = 6;
  final Random _rng = Random.secure();
  final TextEditingController inputController = TextEditingController();
  late String _code = _nextCode();
  int _seed = 0;
  bool _hasError = false;

  String get code => _code;
  int get seed => _seed;
  bool get hasError => _hasError;
  String _nextCode() => List.generate(codeLength, (_) => _chars[_rng.nextInt(_chars.length)]).join();

  void clearError() { if (_hasError) { _hasError = false; notifyListeners(); } }
  void refresh({bool keepError = false}) {
    _code = _nextCode(); _seed++; inputController.clear();
    if (!keepError) _hasError = false;
    notifyListeners();
  }

  /// Kembalikan `null` jika valid, atau pesan error ramah + acak ulang jika gagal/kosong.
  String? validate() {
    final input = inputController.text.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    if (input.isEmpty || input != _code) {
      _hasError = true;
      refresh(keepError: true);
      return input.isEmpty
          ? 'Silakan masukkan kode CAPTCHA terlebih dahulu.'
          : 'Kode CAPTCHA tidak sesuai. Silakan coba lagi.';
    }
    _hasError = false; notifyListeners();
    return null;
  }

  @override
  void dispose() { inputController.dispose(); super.dispose(); }
}

/// Widget CAPTCHA kanvas terdistorsi untuk verifikasi keamanan client-side.
class CaptchaWidget extends StatefulWidget {
  final CaptchaController controller;
  final bool enabled;
  const CaptchaWidget({super.key, required this.controller, this.enabled = true});

  @override
  State<CaptchaWidget> createState() => _CaptchaWidgetState();
}

class _CaptchaWidgetState extends State<CaptchaWidget> {
  double _turns = 0;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final hasErr = widget.controller.hasError;
        final border = hasErr ? colors.error : colors.primary.withValues(alpha: 0.35);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Row(children: [
              Icon(Icons.verified_user_outlined, size: 15, color: colors.primary),
              const SizedBox(width: 4),
              Text('Verifikasi Keamanan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: colors.onSurface)),
            ]),
            Text('Ketik ${CaptchaController.codeLength} karakter', style: TextStyle(fontSize: 11, color: colors.onSurface.withValues(alpha: 0.55))),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Container(
              decoration: BoxDecoration(border: Border.all(color: colors.primary.withValues(alpha: 0.35)), borderRadius: BorderRadius.circular(10)),
              clipBehavior: Clip.antiAlias,
              child: CustomPaint(size: const Size(146, 44), painter: _CaptchaPainter(widget.controller.code, widget.controller.seed)),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 44, height: 44,
              child: IconButton.outlined(
                tooltip: 'Muat ulang kode CAPTCHA',
                style: IconButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), side: BorderSide(color: colors.primary.withValues(alpha: 0.3))),
                onPressed: widget.enabled ? () { setState(() => _turns += 0.5); widget.controller.refresh(); } : null,
                icon: AnimatedRotation(turns: _turns, duration: const Duration(milliseconds: 280), child: Icon(Icons.refresh_rounded, size: 20, color: colors.primary)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(height: 44, child: TextField(
                controller: widget.controller.inputController,
                enabled: widget.enabled,
                maxLength: CaptchaController.codeLength,
                textCapitalization: TextCapitalization.characters,
                textAlign: TextAlign.center,
                inputFormatters: [
                  FilteringTextInputFormatter.deny(RegExp(r'\s')),
                  _UpperCaseTextFormatter(),
                ],
                onChanged: (_) => widget.controller.clearError(),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 2),
                decoration: InputDecoration(counterText: '', hintText: 'Kode', contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: border, width: hasErr ? 2 : 1.5))),
              )),
            ),
          ]),
        ]);
      },
    );
  }
}

class _CaptchaPainter extends CustomPainter {
  final String code;
  final int seed;
  static const _palette = [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF1D4ED8), Color(0xFF0C4A6E)];
  _CaptchaPainter(this.code, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final rng = Random(code.hashCode ^ seed);
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(colors: [Color(0xFFDBEAFE), Color(0xFFEFF6FF), Color(0xFFE0F2FE), Color(0xFFCBD5E1)]).createShader(rect));
    final grid = Paint()..color = const Color(0x2E1E40AF)..strokeWidth = 0.9;
    for (double x = -size.height; x < size.width + size.height; x += 11) { canvas.drawLine(Offset(x, 0), Offset(x + size.height * 0.7, size.height), grid); }
    final step = (size.width - 18) / code.length;
    for (int i = 0; i < code.length; i++) {
      final tp = TextPainter(text: TextSpan(text: code[i], style: TextStyle(fontSize: 19 + rng.nextDouble() * 3, fontWeight: FontWeight.w800, color: _palette[rng.nextInt(_palette.length)])), textDirection: TextDirection.ltr)..layout();
      canvas.save();
      canvas.translate(9 + step * (i + 0.5) + (rng.nextDouble() - 0.5) * 3, size.height / 2 + (rng.nextDouble() - 0.5) * 5);
      canvas.rotate((rng.nextDouble() - 0.5) * 0.55);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
    for (int i = 0; i < 3; i++) {
      final p = Path()..moveTo(0, rng.nextDouble() * size.height)..quadraticBezierTo(size.width * 0.5, rng.nextDouble() * size.height, size.width, rng.nextDouble() * size.height);
      canvas.drawPath(p, Paint()..color = _palette[i % _palette.length].withValues(alpha: 0.35)..style = PaintingStyle.stroke..strokeWidth = 1.1);
    }
    for (int i = 0; i < 28; i++) { canvas.drawCircle(Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height), 0.7 + rng.nextDouble() * 0.8, Paint()..color = _palette[i % _palette.length].withValues(alpha: 0.32)); }
  }

  @override
  bool shouldRepaint(_CaptchaPainter old) => old.code != code || old.seed != seed;
}

/// Memaksa seluruh huruf yang diketik atau ditempel pada kolom CAPTCHA langsung menjadi HURUF BESAR.
class _UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final upper = newValue.text.toUpperCase();
    if (upper == newValue.text) {
      return newValue;
    }
    return newValue.copyWith(text: upper);
  }
}
