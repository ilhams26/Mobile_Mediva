import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../services/http_client.dart';
import '../utils/confirm_dialog.dart';
import 'login_screen.dart';

class AccountSecurityScreen extends StatefulWidget {
  const AccountSecurityScreen({super.key});

  @override
  State<AccountSecurityScreen> createState() => _AccountSecurityScreenState();
}

class _AccountSecurityScreenState extends State<AccountSecurityScreen> {
  final TextEditingController _oldPassController = TextEditingController();
  final TextEditingController _newPassController = TextEditingController();
  final TextEditingController _confirmPassController = TextEditingController();

  bool _isObscureOld = true;
  bool _isObscureNew = true;
  bool _isObscureConfirm = true;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _oldPassController.dispose();
    _newPassController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  void _showSnack(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  Future<void> _simpanPassword() async {
    if (_isSubmitting) return;

    if (_oldPassController.text.isEmpty ||
        _newPassController.text.isEmpty ||
        _confirmPassController.text.isEmpty) {
      _showSnack('Isi semua kolom password!', Colors.red);
      return;
    }
    if (_newPassController.text.length < 8) {
      _showSnack('Password baru minimal 8 karakter!', Colors.red);
      return;
    }
    if (_newPassController.text != _confirmPassController.text) {
      _showSnack('Konfirmasi password tidak cocok!', Colors.red);
      return;
    }

    final confirmed = await showDestructiveConfirmDialog(
      context,
      title: 'Ubah Password',
      message:
          'Setelah password diubah, akun Anda akan dikeluarkan dari semua perangkat dan Anda perlu masuk kembali. Lanjutkan?',
      cancelLabel: 'Batal',
      confirmLabel: 'Ya, Ubah Password',
      icon: Icons.lock_reset_rounded,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isSubmitting = true);

    final result = await ApiService.changePassword(
      currentPassword: _oldPassController.text,
      password: _newPassController.text,
      passwordConfirmation: _confirmPassController.text,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result.success) {
      await HttpClient.clearToken();
      if (!mounted) return;
      _showSnack(result.message, Colors.green);
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    } else {
      _showSnack(result.message, Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Keamanan Akun',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.shield_outlined,
                    color: colorScheme.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Gunakan password minimal 8 karakter. Setelah password berhasil diubah, Anda akan diminta masuk kembali untuk keamanan akun.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: colorScheme.onSurface.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Ganti Password',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _oldPassController,
              obscureText: _isObscureOld,
              enabled: !_isSubmitting,
              decoration: InputDecoration(
                labelText: 'Password Lama',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(
                    _isObscureOld ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () =>
                      setState(() => _isObscureOld = !_isObscureOld),
                ),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _newPassController,
              obscureText: _isObscureNew,
              enabled: !_isSubmitting,
              decoration: InputDecoration(
                labelText: 'Password Baru (min. 8 karakter)',
                prefixIcon: const Icon(Icons.lock),
                suffixIcon: IconButton(
                  icon: Icon(
                    _isObscureNew ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () =>
                      setState(() => _isObscureNew = !_isObscureNew),
                ),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _confirmPassController,
              obscureText: _isObscureConfirm,
              enabled: !_isSubmitting,
              decoration: InputDecoration(
                labelText: 'Konfirmasi Password Baru',
                prefixIcon: const Icon(Icons.lock_reset),
                suffixIcon: IconButton(
                  icon: Icon(
                    _isObscureConfirm ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () =>
                      setState(() => _isObscureConfirm = !_isObscureConfirm),
                ),
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade500,
                  foregroundColor: Colors.white,
                ),
                onPressed: _isSubmitting ? null : _simpanPassword,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Ubah Password',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
