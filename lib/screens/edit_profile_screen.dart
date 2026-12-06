import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/api_service.dart';
import '../services/http_client.dart';
import 'login_screen.dart';

class EditProfileScreen extends StatefulWidget {
  final UserProfile? userData;
  const EditProfileScreen({super.key, required this.userData});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  // Controller Profil
  late TextEditingController nameController;
  late TextEditingController dobController;
  String? selectedGender;

  // Controller Password
  TextEditingController oldPassController = TextEditingController();
  TextEditingController newPassController = TextEditingController();
  TextEditingController confirmPassController = TextEditingController();
  bool _isObscureOld = true;
  bool _isObscureNew = true;
  bool _isObscureConfirm = true;

  @override
  void initState() {
    super.initState();
    String tglLahir = widget.userData?.tanggalLahir ?? '';
    if (tglLahir.contains('T')) tglLahir = tglLahir.split('T')[0];

    nameController = TextEditingController(text: widget.userData?.username);
    dobController = TextEditingController(text: tglLahir);

    String? genderAsli = widget.userData?.jenisKelamin;
    if (genderAsli != null &&
        (genderAsli.toUpperCase() == 'L' || genderAsli.toUpperCase() == 'P')) {
      selectedGender = genderAsli.toUpperCase();
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    dobController.dispose();
    oldPassController.dispose();
    newPassController.dispose();
    confirmPassController.dispose();
    super.dispose();
  }

  void _simpanProfil() async {
    final username = nameController.text.trim();
    if (username.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nama / Username tidak boleh kosong.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Menyimpan profil...')));

    final result = await ApiService.updateProfile(
      username: username,
      tanggalLahir: dobController.text.trim(),
      jenisKelamin: selectedGender,
    );

    if (!mounted) return;

    if (result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context, true); // Kembali bawa nilai true
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _simpanPassword() async {
    if (oldPassController.text.isEmpty ||
        newPassController.text.isEmpty ||
        confirmPassController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Isi semua kolom password!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (newPassController.text.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password baru minimal 8 karakter!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (newPassController.text != confirmPassController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Konfirmasi password tidak cocok!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Mengubah password...')));

    final result = await ApiService.changePassword(
      currentPassword: oldPassController.text,
      password: newPassController.text,
      passwordConfirmation: confirmPassController.text,
    );

    if (!mounted) return;

    if (result.success) {
      await HttpClient.clearToken();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final parsedDob = DateTime.tryParse(dobController.text);
    final initialDob = (parsedDob != null && !parsedDob.isAfter(yesterday))
        ? parsedDob
        : DateTime(2000, 1, 1);

    return Scaffold(
      appBar: AppBar(title: const Text("Edit Profil & Keamanan")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- KARTU EDIT PROFIL ---
            const Text(
              "Data Pribadi",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Nama Lengkap',
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: dobController,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Tanggal Lahir',
                prefixIcon: Icon(Icons.calendar_today),
              ),
              onTap: () async {
                DateTime? pickedDate = await showDatePicker(
                  context: context,
                  initialDate: initialDob,
                  firstDate: DateTime(1950),
                  lastDate: yesterday,
                );
                if (pickedDate != null) {
                  setState(
                    () => dobController.text =
                        "${pickedDate.year}-${pickedDate.month.toString().padLeft(2, '0')}-${pickedDate.day.toString().padLeft(2, '0')}",
                  );
                }
              },
            ),
            const SizedBox(height: 15),
            DropdownButtonFormField<String>(
              initialValue: selectedGender,
              decoration: const InputDecoration(
                labelText: 'Jenis Kelamin',
                prefixIcon: Icon(Icons.wc),
              ),
              items: const [
                DropdownMenuItem(value: 'L', child: Text("Laki-laki")),
                DropdownMenuItem(value: 'P', child: Text("Perempuan")),
              ],
              onChanged: (val) => setState(() => selectedGender = val),
            ),
            const SizedBox(height: 15),
            SizedBox(
              width: double.infinity,
              height: 45,
              child: ElevatedButton(
                onPressed: _simpanProfil,
                child: const Text("Simpan Profil"),
              ),
            ),

            const Divider(height: 50, thickness: 1),

            // --- KARTU GANTI PASSWORD ---
            const Text(
              "Ganti Password",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: oldPassController,
              obscureText: _isObscureOld,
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
              controller: newPassController,
              obscureText: _isObscureNew,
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
              controller: confirmPassController,
              obscureText: _isObscureConfirm,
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
            const SizedBox(height: 15),
            SizedBox(
              width: double.infinity,
              height: 45,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade400,
                  foregroundColor: Colors.white,
                ),
                onPressed: _simpanPassword,
                child: const Text("Ubah Password"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
