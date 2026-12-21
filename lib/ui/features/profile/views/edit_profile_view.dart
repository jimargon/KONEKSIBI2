import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';
import 'package:isyarat/ui/core/theme/app_radius.dart';
import 'package:isyarat/ui/core/theme/app_spacing.dart';
import 'package:isyarat/ui/core/theme/app_typography.dart';
import 'package:isyarat/ui/features/profile/view_models/profile_view_model.dart';

/// Halaman edit profil (redesain 10 Des 2026): foto, nama, nomor HP,
/// dan jenis kelamin BISA DIEDIT dan tersimpan di Supabase. Email hanya
/// ditampilkan (dari pendaftaran, tidak bisa diubah). Tanpa bio.
///
/// ViewModel yang sama dipakai dari halaman Profil (diteruskan lewat
/// konstruktor + ChangeNotifierProvider.value), supaya setelah simpan
/// halaman Profil di belakang langsung menampilkan data baru.
class EditProfileView extends StatefulWidget {
  final ProfileViewModel viewModel;

  const EditProfileView({super.key, required this.viewModel});

  @override
  State<EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends State<EditProfileView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late final TextEditingController _phoneController;
  String? _gender;
  XFile? _pickedImage;
  Uint8List? _pickedBytes;
  bool _saveFailed = false;

  @override
  void initState() {
    super.initState();
    final vm = widget.viewModel;
    _namaController = TextEditingController(text: vm.nama);
    _phoneController = TextEditingController(text: vm.phone);
    _gender = vm.gender;
  }

  @override
  void dispose() {
    _namaController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      setState(() {
        _pickedImage = picked;
        _pickedBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Foto tidak bisa dipilih: $e')),
      );
    }
  }

  /// Hapus foto profil (keputusan Azis 18 Des 2026): minta
  /// konfirmasi dulu, lalu hapus lewat ViewModel. Akun dan
  /// progres belajar tidak berubah.
  Future<void> _confirmDeletePhoto(ProfileViewModel vm) async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus foto profil?'),
        content: const Text(
          'Foto profilmu akan dihapus. Akun dan progres '
          'belajarmu tetap ada.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;
    final ok = await vm.deletePhoto();
    if (!mounted) return;
    if (ok) {
      // Foto pilihan yang belum disimpan ikut dibersihkan supaya
      // tampilan langsung kembali ke huruf awal nama.
      setState(() {
        _pickedImage = null;
        _pickedBytes = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto profil berhasil dihapus.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            vm.errorMessage ??
                'Foto gagal dihapus. Periksa koneksi lalu coba lagi.',
          ),
        ),
      );
    }
  }

  String? _validateNama(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Nama harus diisi.';
    }
    return null;
  }

  String? _validatePhone(String? value) {
    final text = (value ?? '').trim();
    // Nomor HP BOLEH KOSONG saat mengedit (mis. hanya ganti nama).
    // Kalau diisi, formatnya tetap dicek di bawah.
    if (text.isEmpty) return null;
    final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 9) {
      return 'Nomor HP kurang lengkap (minimal 9 angka).';
    }
    if (!RegExp(r'^\+?[0-9 ]+$').hasMatch(text)) {
      return 'Nomor HP hanya boleh berisi angka (boleh diawali +).';
    }
    return null;
  }

  Future<void> _save(ProfileViewModel vm) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saveFailed = false);
    final ok = await vm.saveProfile(
      nama: _namaController.text,
      phone: _phoneController.text,
      gender: _gender,
      avatarFile: _pickedImage,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil berhasil disimpan.')),
      );
    } else {
      setState(() => _saveFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ProfileViewModel>.value(
      value: widget.viewModel,
      child: _EditProfileForm(
        formKey: _formKey,
        namaController: _namaController,
        phoneController: _phoneController,
        gender: _gender,
        onGenderChanged: (value) => setState(() => _gender = value),
        pickedBytes: _pickedBytes,
        onPickPhoto: _pickPhoto,
        onDeletePhoto: _confirmDeletePhoto,
        onSave: _save,
        saveFailed: _saveFailed,
        validateNama: _validateNama,
        validatePhone: _validatePhone,
      ),
    );
  }
}

class _EditProfileForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController namaController;
  final TextEditingController phoneController;
  final String? gender;
  final ValueChanged<String?> onGenderChanged;
  final Uint8List? pickedBytes;
  final VoidCallback onPickPhoto;
  final Future<void> Function(ProfileViewModel vm) onDeletePhoto;
  final Future<void> Function(ProfileViewModel vm) onSave;
  final bool saveFailed;
  final String? Function(String?) validateNama;
  final String? Function(String?) validatePhone;

  const _EditProfileForm({
    required this.formKey,
    required this.namaController,
    required this.phoneController,
    required this.gender,
    required this.onGenderChanged,
    required this.pickedBytes,
    required this.onPickPhoto,
    required this.onDeletePhoto,
    required this.onSave,
    required this.saveFailed,
    required this.validateNama,
    required this.validatePhone,
  });

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfileViewModel>();
    final initial =
        vm.nama.trim().isNotEmpty ? vm.nama.trim()[0].toUpperCase() : '?';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Ubah Profil',
          style: AppTypography.titleLg.copyWith(
            fontWeight: FontWeight.bold,
            color: AppColors.onSurface,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 52,
                      backgroundColor: AppColors.primaryContainer,
                      backgroundImage: pickedBytes != null
                          ? MemoryImage(pickedBytes!)
                          : (vm.avatarUrl != null
                              ? NetworkImage(vm.avatarUrl!)
                              : null) as ImageProvider?,
                      child: pickedBytes == null && vm.avatarUrl == null
                          ? Text(
                              initial,
                              style: AppTypography.displayLg.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                          : null,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: InkWell(
                        onTap: onPickPhoto,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.surface,
                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            size: 18,
                            color: AppColors.onPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Center(
                child: TextButton(
                  onPressed: onPickPhoto,
                  child: const Text('Ganti Foto'),
                ),
              ),
              if (vm.avatarUrl != null && vm.avatarUrl!.isNotEmpty)
                Center(
                  child: TextButton(
                    onPressed:
                        vm.isSaving ? null : () => onDeletePhoto(vm),
                    child: Text(
                      'Hapus Foto',
                      style: TextStyle(color: AppColors.error),
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              if (saveFailed && vm.errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          vm.errorMessage!,
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              TextFormField(
                controller: namaController,
                decoration: const InputDecoration(
                  labelText: 'Nama',
                  hintText: 'Nama lengkap kamu',
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
                validator: validateNama,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: phoneController,
                decoration: const InputDecoration(
                  labelText: 'Nomor HP (opsional)',
                  hintText: 'Contoh: 081234567890',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                validator: validatePhone,
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                value: gender,
                decoration: const InputDecoration(
                  labelText: 'Jenis Kelamin (opsional)',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'Laki-laki',
                    child: Text('Laki-laki'),
                  ),
                  DropdownMenuItem(
                    value: 'Perempuan',
                    child: Text('Perempuan'),
                  ),
                ],
                onChanged: onGenderChanged,
                // Jenis kelamin BOLEH KOSONG saat mengedit: tidak
                // ada validator wajib di sini (nama harus tetap
                // bisa disimpan sendirian).
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Email (dari pendaftaran)',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      vm.email,
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Email tidak bisa diubah.',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  onPressed:
                      vm.isSaving ? null : () => onSave(vm),
                  child: vm.isSaving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.onPrimary,
                          ),
                        )
                      : const Text(
                          'Simpan',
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
