import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../data/services/local_storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/secondary_button.dart';
import '../view_models/settings_view_model.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<SettingsViewModel>(
      create: (ctx) =>
          SettingsViewModel(storageService: ctx.read<LocalStorageService>()),
      child: const _SettingsContent(),
    );
  }
}

class _SettingsContent extends StatelessWidget {
  const _SettingsContent();

  void _showFeedback(
    BuildContext context,
    String message, {
    IconData icon = Icons.check_circle,
  }) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SettingsViewModel>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                'Pengaturan & Aksesibilitas',
                style: AppTypography.headlineMd,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              'Modul Belajar & Sensor Kamera',
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.restart_alt, size: 16),
            label: const Text('Reset Default'),
            onPressed: () async {
              await vm.restoreDefaults();
              if (context.mounted) {
                _showFeedback(
                  context,
                  'Pengaturan dikembalikan ke standar awal',
                  icon: Icons.restart_alt,
                );
              }
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.margin,
          vertical: AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Tutor Banner Card
            _buildTutorBanner(context),
            const SizedBox(height: AppSpacing.md),

            // Seksi 1: Deteksi AI & Kamera
            _buildDetectionSection(context, vm),
            const SizedBox(height: AppSpacing.md),

            // Seksi 2: Dialek & Model Isyarat
            _buildDialectSection(context, vm),
            const SizedBox(height: AppSpacing.md),

            // Seksi 3: Umpan Balik Inklusif
            _buildAccessibilitySection(context, vm),
            const SizedBox(height: AppSpacing.md),

            // Seksi 4: Data Offline & Privasi
            _buildStoragePrivacySection(context, vm),
            const SizedBox(height: AppSpacing.lg),

            // Bottom Action Buttons
            PrimaryButton(
              label: 'Simpan Perubahan',
              icon: Icons.check_circle,
              onPressed: () async {
                await vm.saveSettings();
                if (context.mounted) {
                  _showFeedback(context, 'Konfigurasi aksesibilitas disimpan!');
                }
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            SecondaryButton(
              label: 'Pulihkan ke Pengaturan Awal',
              icon: Icons.settings_backup_restore,
              onPressed: () async {
                await vm.restoreDefaults();
                if (context.mounted) {
                  _showFeedback(
                    context,
                    'Pengaturan dikembalikan ke standar awal',
                    icon: Icons.restart_alt,
                  );
                }
              },
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  Widget _buildTutorBanner(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.primaryContainer,
            child: const Icon(Icons.school, color: AppColors.primary, size: 28),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Halo! Sesuaikan preferensi latihanmu',
                  style: AppTypography.labelLg.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Optimalkan kamera dan sensor agar deteksi isyarat lebih akurat.',
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetectionSection(BuildContext context, SettingsViewModel vm) {
    final s = vm.settings;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: AppColors.surfaceContainer,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.sensors,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Deteksi AI & Kamera',
                            style: AppTypography.titleLg,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Model On-Device v2.4 (MediaPipe)',
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.onSurfaceVariant,
                              fontWeight: FontWeight.normal,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primaryFixed,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  '100% Offline',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Tangan Dominan
          Text(
            'Tangan Dominan',
            style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'kanan', label: Text('Kanan')),
                ButtonSegment(value: 'kiri', label: Text('Kiri')),
                ButtonSegment(value: 'kedua', label: Text('Keduanya')),
              ],
              selected: {s.dominantHand},
              onSelectionChanged: (val) {
                if (val.isNotEmpty) vm.setDominantHand(val.first);
              },
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Sensitivitas Deteksi Slider
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sensitivitas Deteksi',
                      style: AppTypography.labelLg.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Ambang batas kecocokan kecerdasan buatan dalam mengenali gestur',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  '${s.sensitivityThreshold.toInt()}% (Rekomendasi)',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          Slider(
            value: s.sensitivityThreshold,
            min: 50.0,
            max: 95.0,
            divisions: 9,
            activeColor: AppColors.primary,
            label: '${s.sensitivityThreshold.toInt()}%',
            onChanged: (val) => vm.setSensitivityThreshold(val),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Rendah (Cepat)',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurfaceVariant,
                    fontWeight: FontWeight.normal,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Flexible(
                child: Text(
                  'Seimbang',
                  textAlign: TextAlign.center,
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurfaceVariant,
                    fontWeight: FontWeight.normal,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Flexible(
                child: Text(
                  'Tinggi (Presisi)',
                  textAlign: TextAlign.right,
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurfaceVariant,
                    fontWeight: FontWeight.normal,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Frame Rate & Skeleton Toggle
          LayoutBuilder(
            builder: (context, constraints) {
              final isSmall = constraints.maxWidth < 300;
              final fpsCard = Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'FPS Kamera',
                                style: AppTypography.labelMd.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Kecepatan bingkai per detik (Frame Per Second)',
                                style: AppTypography.labelSm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                  fontSize: 10,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        // Teks status dibungkus Flexible + ellipsis: di layar
                        // sempit kartu FPS hanya ~140 px lebarnya, teks ini
                        // tidak boleh mendesak kolom judul sampai overflow.
                        Flexible(
                          child: Text(
                            'Aktif: ${s.cameraFps} FPS',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.secondary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<int>(
                        showSelectedIcon: false,
                        style: SegmentedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                        segments: const [
                          ButtonSegment(
                            value: 30,
                            label: Text(
                              '30 FPS',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                          ButtonSegment(
                            value: 60,
                            label: Text(
                              '60 FPS',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                        selected: {s.cameraFps},
                        onSelectionChanged: (val) {
                          if (val.isNotEmpty) vm.setCameraFps(val.first);
                        },
                      ),
                    ),
                  ],
                ),
              );

              final overlayCard = Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Overlay Tulang (MediaPipe)',
                            style: AppTypography.labelMd.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Titik neon sendi tangan MediaPipe AI',
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.onSurfaceVariant,
                              fontWeight: FontWeight.normal,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: s.showSkeletonOverlay,
                      activeThumbColor: AppColors.primary,
                      onChanged: (val) => vm.setShowSkeleton(val),
                    ),
                  ],
                ),
              );

              if (isSmall) {
                return Column(
                  children: [
                    fpsCard,
                    const SizedBox(height: AppSpacing.sm),
                    overlayCard,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: fpsCard),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: overlayCard),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),

          // Tombol Uji Kalibrasi
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.view_in_ar, color: AppColors.primary),
              // Label dibungkus Flexible + FittedBox (pola yang sama
              // seperti PrimaryButton/SecondaryButton): teks 36 karakter
              // ini lebih lebar dari kartu di layar sempit dan sebelumnya
              // overflow karena tidak bisa mengecil. Warna/tema tidak diubah.
              label: Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Uji & Kalibrasi Sensor Kamera Langsung',
                    maxLines: 1,
                  ),
                ),
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              onPressed: () {
                _showFeedback(
                  context,
                  'Membuka mode kalibrasi sensor MediaPipe...',
                  icon: Icons.view_in_ar,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDialectSection(BuildContext context, SettingsViewModel vm) {
    final s = vm.settings;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.translate,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dialek & Model Isyarat',
                      style: AppTypography.titleLg,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Standar pembelajaran visual resmi Indonesia',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                        fontWeight: FontWeight.normal,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // 3 Radio Options
          _dialectRadioCard(
            title: 'BISINDO Standar Nasional',
            badge: 'Resmi & Umum',
            desc: 'Standar Bahasa Isyarat Indonesia untuk pembelajaran umum, modul visual, dan tata bahasa baku.',
            value: 'bisindo_standar',
            groupValue: s.dialect,
            onChanged: (v) => vm.setDialect(v!),
          ),
          const SizedBox(height: 6),
          _dialectRadioCard(
            title: 'BISINDO Percakapan Sehari-hari',
            badge: 'Komunitas Tuli',
            desc: 'Ekspresi natural, idiom lokal, dan interaksi luwes yang digunakan komunitas Tuli sehari-hari.',
            value: 'bisindo_percakapan',
            groupValue: s.dialect,
            onChanged: (v) => vm.setDialect(v!),
          ),
          const SizedBox(height: 6),
          _dialectRadioCard(
            title: 'BISINDO Alfabet & Isyarat Khusus',
            badge: 'Fingerspelling',
            desc: 'Fokus ketelitian ejaan jari (daktilologi), angka, nama diri, serta kosakata teknis khusus.',
            value: 'bisindo_alfabet',
            groupValue: s.dialect,
            onChanged: (v) => vm.setDialect(v!),
          ),
          const SizedBox(height: AppSpacing.md),

          // Sudut Pandang Video Pelatih
          Text(
            'Sudut Pandang Video Pelatih',
            style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              segments: const [
                ButtonSegment(
                  value: 'front',
                  label: Text('Depan', style: TextStyle(fontSize: 11)),
                ),
                ButtonSegment(
                  value: 'mirror',
                  label: Text('Cermin', style: TextStyle(fontSize: 11)),
                ),
                ButtonSegment(
                  value: '3d',
                  label: Text('3D Rotasi', style: TextStyle(fontSize: 11)),
                ),
              ],
              selected: {s.videoAngle},
              onSelectionChanged: (val) {
                if (val.isNotEmpty) vm.setVideoAngle(val.first);
              },
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Kecepatan Putar Default
          Text(
            'Kecepatan Putar Default',
            style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<double>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 2),
              ),
              segments: const [
                ButtonSegment(
                  value: 0.5,
                  label: Text('0.5x', style: TextStyle(fontSize: 11)),
                ),
                ButtonSegment(
                  value: 0.75,
                  label: Text('0.75x', style: TextStyle(fontSize: 11)),
                ),
                ButtonSegment(
                  value: 1.0,
                  label: Text('1.0x', style: TextStyle(fontSize: 11)),
                ),
                ButtonSegment(
                  value: 1.25,
                  label: Text('1.25x', style: TextStyle(fontSize: 11)),
                ),
              ],
              selected: {s.playbackSpeed},
              onSelectionChanged: (val) {
                if (val.isNotEmpty) vm.setPlaybackSpeed(val.first);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _dialectRadioCard({
    required String title,
    required String badge,
    required String desc,
    required String value,
    required String groupValue,
    required ValueChanged<String?> onChanged,
  }) {
    final isSelected = value == groupValue;

    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.surfaceContainerLow : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.outlineVariant,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 20,
              height: 20,
              margin: const EdgeInsets.only(top: 2, right: 8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? AppColors.primary : AppColors.outline,
                  width: 2,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  : null,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: AppTypography.labelLg.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryFixed,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          badge,
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.primaryDark,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    desc,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccessibilitySection(
    BuildContext context,
    SettingsViewModel vm,
  ) {
    final s = vm.settings;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.accessibility_new,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Umpan Balik Inklusif',
                      style: AppTypography.titleLg,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Sensori getar, audio TTS, & kontras tampilan',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                        fontWeight: FontWeight.normal,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Haptic Feedback Switch
          _toggleTile(
            icon: Icons.vibration,
            title: 'Getaran Haptik Konfirmasi',
            subtitle: 'Pulsa getar saat pola isyarat terverifikasi benar',
            value: s.hapticFeedback,
            onChanged: (v) => vm.setHapticFeedback(v),
          ),
          const SizedBox(height: AppSpacing.sm),

          // TTS Audio Switch
          _toggleTile(
            icon: Icons.record_voice_over,
            title: 'Bantuan Suara (Text-to-Speech)',
            subtitle: 'Membacakan kata untuk Teman Dengar & pendamping',
            value: s.ttsAudioPrompt,
            onChanged: (v) => vm.setTtsAudioPrompt(v),
          ),
          const SizedBox(height: AppSpacing.sm),

          // High Contrast Switch
          _toggleTile(
            icon: Icons.contrast,
            title: 'Garis Kontras Tinggi',
            subtitle: 'Pertebal garis pembatas tangan dalam kondisi redup',
            value: s.highContrastOutline,
            onChanged: (v) => vm.setHighContrast(v),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Closed Captions Switch
          _toggleTile(
            icon: Icons.closed_caption,
            title: 'Teks Panduan (Closed Captions)',
            subtitle: 'Transkripsi visual otomatis pada setiap klip tutor',
            value: s.closedCaptions,
            onChanged: (v) => vm.setClosedCaptions(v),
          ),
          const SizedBox(height: AppSpacing.md),

          // Text Size Segmented Switch
          Text(
            'Ukuran Teks & Label Isyarat',
            style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              segments: const [
                ButtonSegment(
                  value: 'normal',
                  label: Text('Normal', style: TextStyle(fontSize: 11)),
                ),
                ButtonSegment(
                  value: 'besar',
                  label: Text('Besar', style: TextStyle(fontSize: 11)),
                ),
                ButtonSegment(
                  value: 'ekstra',
                  label: Text('Ekstra', style: TextStyle(fontSize: 11)),
                ),
              ],
              selected: {s.textSize},
              onSelectionChanged: (val) {
                if (val.isNotEmpty) vm.setTextSize(val.first);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _toggleTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 22),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.labelLg.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  subtitle,
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurfaceVariant,
                    fontWeight: FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: AppColors.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildStoragePrivacySection(
    BuildContext context,
    SettingsViewModel vm,
  ) {
    final s = vm.settings;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.storage,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Data Offline & Privasi',
                      style: AppTypography.titleLg,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Kamus terunduh dan jaminan keamanan lokal',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                        fontWeight: FontWeight.normal,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Model Isyarat Terpasang Card
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Model Isyarat Terpasang',
                            style: AppTypography.labelLg.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Model MediaPipe On-Device (AI Lokal)',
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      s.modelStorageInfo,
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: const LinearProgressIndicator(
                    value: 0.28,
                    backgroundColor: AppColors.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                    minHeight: 6,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Pembaruan: 2 hari lalu',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.onSurfaceVariant,
                          fontWeight: FontWeight.normal,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: TextButton.icon(
                        icon: const Icon(Icons.download, size: 14),
                        label: const Text(
                          'Perbarui Model',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: () {
                          _showFeedback(
                            context,
                            'Model MediaPipe v2.4 sudah mutakhir',
                            icon: Icons.cloud_done,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Cache Rekaman Card
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cache Rekaman Latihan',
                        style: AppTypography.labelLg.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Cache Rekaman Sementara (${s.cacheSizeInfo}) • Data video lokal',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.onSurfaceVariant,
                          fontWeight: FontWeight.normal,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.delete_sweep, size: 16),
                  label: Text(
                    vm.isCacheCleared ? 'Dibersihkan' : 'Bersihkan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: vm.isCacheCleared
                      ? null
                      : () async {
                          await vm.clearCache();
                          if (context.mounted) {
                            _showFeedback(
                              context,
                              'Cache kamera berhasil dikosongkan',
                            );
                          }
                        },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // 100% Pemrosesan Lokal di Perangkat Banner
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryFixed,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.shield,
                    color: AppColors.primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '100% Pemrosesan Lokal di Perangkat',
                        style: AppTypography.labelLg.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Semua analisis gerakan tangan diproses secara real-time di chipset ponsel Anda. Rekaman video tidak pernah disimpan, direkam, atau dikirimkan ke server cloud mana pun demi menjaga privasi penuh Anda.',
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
