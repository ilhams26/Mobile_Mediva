import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/user_profile.dart';
import '../services/api_service.dart';
import '../utils/confirm_dialog.dart';
import '../widgets/user_avatar_widget.dart';

class EditProfileScreen extends StatefulWidget {
  final UserProfile? userData;
  const EditProfileScreen({super.key, required this.userData});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _dobController;
  String? _selectedGender;

  String? _currentAvatarUrl;
  Uint8List? _previewAvatarBytes;
  bool _isUploadingAvatar = false;
  bool _isSavingProfile = false;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    String tglLahir = widget.userData?.tanggalLahir ?? '';
    if (tglLahir.contains('T')) tglLahir = tglLahir.split('T')[0];

    _nameController = TextEditingController(text: widget.userData?.username);
    _dobController = TextEditingController(text: tglLahir);
    _currentAvatarUrl = widget.userData?.avatarUrl;

    String? genderAsli = widget.userData?.jenisKelamin;
    if (genderAsli != null &&
        (genderAsli.toUpperCase() == 'L' || genderAsli.toUpperCase() == 'P')) {
      _selectedGender = genderAsli.toUpperCase();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  void _showSnack(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  Future<void> _handleAvatarAction() async {
    if (_isUploadingAvatar) return;

    final pick = await showAvatarPickerSheet(
      context,
      hasExistingAvatar:
          (_currentAvatarUrl != null && _currentAvatarUrl!.isNotEmpty) ||
              _previewAvatarBytes != null,
    );

    if (!mounted || pick == null) return;

    if (pick.errorMessage != null) {
      _showSnack(pick.errorMessage!, Colors.red);
      return;
    }

    if (pick.removeAvatar) {
      final confirmed = await showDestructiveConfirmDialog(
        context,
        title: 'Hapus Foto Profil',
        message: 'Apakah Anda yakin ingin menghapus foto profil saat ini?',
        cancelLabel: 'Batal',
        confirmLabel: 'Ya, Hapus',
        icon: Icons.delete_outline_rounded,
      );
      if (!confirmed || !mounted) return;

      setState(() => _isUploadingAvatar = true);
      final result = await ApiService.deleteAvatar();
      if (!mounted) return;
      setState(() {
        _isUploadingAvatar = false;
        if (result.success) {
          _currentAvatarUrl = null;
          _previewAvatarBytes = null;
          _hasChanges = true;
        }
      });
      _showSnack(result.message, result.success ? Colors.green : Colors.red);
      return;
    }

    if (pick.hasFile) {
      setState(() {
        _previewAvatarBytes = pick.bytes;
        _isUploadingAvatar = true;
      });

      final result = await ApiService.uploadAvatar(
        bytes: pick.bytes!,
        filename: pick.filename!,
      );

      if (!mounted) return;
      setState(() {
        _isUploadingAvatar = false;
        if (result.success) {
          final updated = result.data != null
              ? UserProfile.fromJson(result.data!)
              : null;
          if (updated?.avatarUrl != null) {
            _currentAvatarUrl = updated!.avatarUrl;
            _previewAvatarBytes = null;
          }
          _hasChanges = true;
        } else {
          _previewAvatarBytes = null;
        }
      });

      _showSnack(result.message, result.success ? Colors.green : Colors.red);
    }
  }

  Future<void> _simpanProfil() async {
    if (_isSavingProfile) return;

    final username = _nameController.text.trim();
    if (username.isEmpty) {
      _showSnack('Nama / Username tidak boleh kosong.', Colors.red);
      return;
    }

    setState(() => _isSavingProfile = true);

    final result = await ApiService.updateProfile(
      username: username,
      tanggalLahir: _dobController.text.trim(),
      jenisKelamin: _selectedGender,
    );

    if (!mounted) return;
    setState(() => _isSavingProfile = false);

    if (result.success) {
      _showSnack(result.message, Colors.green);
      Navigator.pop(context, true);
    } else {
      _showSnack(result.message, Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final parsedDob = DateTime.tryParse(_dobController.text);
    final initialDob = (parsedDob != null && !parsedDob.isAfter(yesterday))
        ? parsedDob
        : DateTime(2000, 1, 1);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.pop(context, _hasChanges);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Edit Profil',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- BAGIAN FOTO PROFIL ---
              Center(
                child: Column(
                  children: [
                    UserAvatarWidget(
                      avatarUrl: _currentAvatarUrl,
                      previewBytes: _previewAvatarBytes,
                      radius: 54,
                      showEditBadge: true,
                      isUploading: _isUploadingAvatar,
                      onTap: _handleAvatarAction,
                    ),
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed:
                          _isUploadingAvatar ? null : _handleAvatarAction,
                      icon: Icon(
                        Icons.photo_camera_outlined,
                        size: 18,
                        color: colorScheme.primary,
                      ),
                      label: Text(
                        _isUploadingAvatar
                            ? 'Mengunggah foto...'
                            : 'Ubah Foto Profil',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // --- DATA PRIBADI ---
              const Text(
                'Data Pribadi',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: _nameController,
                enabled: !_isSavingProfile,
                decoration: const InputDecoration(
                  labelText: 'Nama Lengkap',
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: _dobController,
                readOnly: true,
                enabled: !_isSavingProfile,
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
                      () => _dobController.text =
                          "${pickedDate.year}-${pickedDate.month.toString().padLeft(2, '0')}-${pickedDate.day.toString().padLeft(2, '0')}",
                    );
                  }
                },
              ),
              const SizedBox(height: 15),
              DropdownButtonFormField<String>(
                initialValue: _selectedGender,
                decoration: const InputDecoration(
                  labelText: 'Jenis Kelamin',
                  prefixIcon: Icon(Icons.wc),
                ),
                items: const [
                  DropdownMenuItem(value: 'L', child: Text('Laki-laki')),
                  DropdownMenuItem(value: 'P', child: Text('Perempuan')),
                ],
                onChanged: _isSavingProfile
                    ? null
                    : (val) => setState(() => _selectedGender = val),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _isSavingProfile ? null : _simpanProfil,
                  child: _isSavingProfile
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Simpan Profil',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
