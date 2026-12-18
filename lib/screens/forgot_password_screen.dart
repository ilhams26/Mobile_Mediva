import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  // 1: Kirim OTP, 2: Verifikasi OTP, 3: Reset Password
  int _step = 1;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  void _showSnack(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  Future<void> _kirimOtp() async {
    final identifier = _identifierController.text.trim();
    if (identifier.isEmpty) {
      _showSnack('Masukkan username atau nomor HP!', Colors.red);
      return;
    }

    setState(() => _isLoading = true);
    final result = await ApiService.requestForgotPasswordOtp(identifier);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.success) {
      setState(() => _step = 2);
      _showSnack(result.message, Colors.green);
    } else {
      _showSnack(result.message, Colors.red);
    }
  }

  Future<void> _verifikasiOtp() async {
    final identifier = _identifierController.text.trim();
    final otp = _otpController.text.trim();
    if (otp.length != 6) {
      _showSnack('Kode OTP harus 6 digit angka!', Colors.red);
      return;
    }

    setState(() => _isLoading = true);
    final result = await ApiService.verifyForgotPasswordOtp(
      identifier: identifier,
      otp: otp,
    );
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.success) {
      setState(() => _step = 3);
      _showSnack(result.message, Colors.green);
    } else {
      _showSnack(result.message, Colors.red);
    }
  }

  Future<void> _resetPassword() async {
    final identifier = _identifierController.text.trim();
    final otp = _otpController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (password.length < 8) {
      _showSnack('Password minimal 8 karakter!', Colors.red);
      return;
    }
    if (password != confirmPassword) {
      _showSnack('Konfirmasi password tidak cocok!', Colors.red);
      return;
    }

    setState(() => _isLoading = true);
    final result = await ApiService.resetPassword(
      identifier: identifier,
      otp: otp,
      password: password,
      passwordConfirmation: confirmPassword,
    );
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.success) {
      _showSnack(result.message, Colors.green);
      Navigator.pop(context); // Kembali ke halaman Login
    } else {
      _showSnack(result.message, Colors.red);
    }
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String get _stepSubtitle {
    switch (_step) {
      case 1:
        return "Masukkan username atau nomor HP yang terdaftar untuk menerima kode OTP.";
      case 2:
        return "Masukkan 6 digit kode OTP yang telah dikirim ke WhatsApp Anda.";
      default:
        return "Masukkan password baru Anda (minimal 8 karakter).";
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Lupa Password")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Reset Password Anda",
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Text(
              _stepSubtitle,
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 30),

            TextField(
              controller: _identifierController,
              enabled: _step == 1 && !_isLoading,
              keyboardType: TextInputType.text,
              decoration: const InputDecoration(
                labelText: 'Username atau Nomor HP',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 15),

            if (_step >= 2) ...[
              TextField(
                controller: _otpController,
                enabled: _step == 2 && !_isLoading,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: 'Kode OTP (6 Digit)',
                  prefixIcon: Icon(Icons.message),
                ),
              ),
              const SizedBox(height: 15),
            ],

            if (_step == 3) ...[
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Password Baru (min. 8 karakter)',
                  prefixIcon: const Icon(Icons.lock),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off
                          : Icons.visibility,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: _confirmPasswordController,
                obscureText: _obscureConfirm,
                decoration: InputDecoration(
                  labelText: 'Konfirmasi Password Baru',
                  prefixIcon: const Icon(Icons.lock_reset),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureConfirm
                          ? Icons.visibility_off
                          : Icons.visibility,
                    ),
                    onPressed: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                  ),
                ),
              ),
              const SizedBox(height: 15),
            ],

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isLoading
                    ? null
                    : (_step == 1
                        ? _kirimOtp
                        : (_step == 2 ? _verifikasiOtp : _resetPassword)),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        _step == 1
                            ? "Kirim OTP"
                            : (_step == 2 ? "Verifikasi OTP" : "Ubah Password"),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
