import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:isyarat/data/services/bisindo_classifier.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';
import 'package:isyarat/ui/core/theme/app_radius.dart';
import 'package:isyarat/ui/core/theme/app_spacing.dart';
import 'package:isyarat/ui/core/theme/app_typography.dart';
import 'package:isyarat/ui/core/widgets/camera_feed/camera_feed_view.dart';
import 'package:isyarat/ui/features/profile/views/profile_view.dart';
import 'package:isyarat/ui/features/translator/view_models/translator_view_model.dart';

/// Penerjemah langsung huruf A-Z dan angka 0-9 satu mode
/// (MediaPipe web), tanpa suara, tanpa ejaan.
/// Keputusan Azis 19 Des 2026.
class TranslatorView extends StatelessWidget {
  final VoidCallback? onOpenProfile;

  /// True hanya saat tab Penerjemah sedang dibuka. Kamera dan
  /// MediaPipe hanya menyala saat aktif (keputusan Azis
  /// 19 Des 2026: "kamera menyala saat ada di halaman
  /// penerjemah saja").
  final bool aktif;
  const TranslatorView({super.key, this.onOpenProfile, this.aktif = true});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<TranslatorViewModel>(
      create: (_) => TranslatorViewModel(),
      child: _TranslatorContent(onOpenProfile: onOpenProfile, aktif: aktif),
    );
  }
}

class _TranslatorContent extends StatefulWidget {
  final VoidCallback? onOpenProfile;
  final bool aktif;
  const _TranslatorContent({this.onOpenProfile, required this.aktif});

  @override
  State<_TranslatorContent> createState() => _TranslatorContentState();
}

class _TranslatorContentState extends State<_TranslatorContent> {
  CameraController? _cameraController;
  List<CameraDescription> _availableCameras = [];
  bool _isFrontCamera = true;
  bool _isCameraInitializing = false;
  String? _cameraPermissionMessage;
  int _cameraFeedKey = 0;

  @override
  void initState() {
    super.initState();
    // Di web preview tampil lewat getUserMedia (LiveCameraFeed) dan
    // MediaPipe membaca elemen video yang sama. CameraController
    // kedua membuat elemen video lain yang bisa terbaca MediaPipe,
    // sehingga kerangka meleset dari tangan yang tampil.
    if (widget.aktif) _nyalakan();
  }

  @override
  void didUpdateWidget(covariant _TranslatorContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.aktif && !oldWidget.aktif) {
      _nyalakan();
    } else if (!widget.aktif && oldWidget.aktif) {
      _matikan();
    }
  }

  void _nyalakan() {
    context.read<TranslatorViewModel>().mulai();
    if (!kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.aktif) _requestPermissionAndInitCamera();
      });
    }
  }

  void _matikan() {
    // Berhenti membaca titik + MediaPipe berhenti, kamera
    // non-web dilepas. Kamera web mati karena LiveCameraFeed
    // tidak dibangun saat tidak aktif (dispose menghentikan
    // track getUserMedia, lampu kamera padam).
    context.read<TranslatorViewModel>().berhenti();
    _cameraController?.dispose();
    _cameraController = null;
  }

  Future<void> _requestPermissionAndInitCamera() async {
    if (_isCameraInitializing) return;
    _isCameraInitializing = true;
    try {
      final status = await Permission.camera.request();
      if (status.isGranted) {
        final cameras = await availableCameras();
        _availableCameras = cameras;
        if (cameras.isNotEmpty && mounted) {
          await _pasangKamera();
        }
      } else if (mounted) {
        setState(() {
          _cameraPermissionMessage = status.isPermanentlyDenied
              ? 'Izin kamera ditolak secara permanen. Silakan aktifkan izin manual dari Pengaturan.'
              : 'Izin kamera dibutuhkan untuk memakai Penerjemah.';
        });
      }
    } catch (_) {
      // Di web kamera tampil lewat getUserMedia walau jalur ini gagal.
    } finally {
      _isCameraInitializing = false;
    }
  }

  Future<void> _pasangKamera() async {
    final camera = _availableCameras.firstWhere(
      (c) => _isFrontCamera
          ? c.lensDirection == CameraLensDirection.front
          : c.lensDirection == CameraLensDirection.back,
      orElse: () => _availableCameras.first,
    );
    await _cameraController?.dispose();
    final controller = CameraController(
      camera,
      ResolutionPreset.medium,
      enableAudio: false,
    );
    try {
      await controller.initialize();
      if (mounted) {
        setState(() {
          _cameraController = controller;
          _cameraPermissionMessage = null;
        });
        context.read<TranslatorViewModel>().onCameraReady();
      }
    } catch (_) {}
  }

  Future<void> _toggleCamera() async {
    setState(() {
      _isFrontCamera = !_isFrontCamera;
      _cameraFeedKey++;
    });
    if (_availableCameras.isNotEmpty) await _pasangKamera();
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<TranslatorViewModel>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        titleSpacing: AppSpacing.margin,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                'KONEKSIBI',
                style: AppTypography.labelSm.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Penerjemah',
                overflow: TextOverflow.ellipsis,
                style: AppTypography.headlineMd,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: Tooltip(
              message: 'Profil & Statistik',
              child: InkResponse(
                onTap: () {
                  if (widget.onOpenProfile != null) {
                    widget.onOpenProfile!();
                  } else {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ProfileView()),
                    );
                  }
                },
                radius: 24,
                customBorder: const CircleBorder(),
                child: Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  child: const CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.primaryContainer,
                    child: Icon(Icons.person, size: 20, color: AppColors.primary),
                  ),
                ),
              ),
            ),
          ),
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
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(Icons.flip_camera_ios_outlined),
                  tooltip: 'Ganti Kamera',
                  onPressed: _toggleCamera,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            // Bingkai kotak tetap (keputusan Azis 21 Des 2026:
            // "bingkainya fiks kotak, pangkas dari kamera").
            // Gambar kamera dipangkas mengisi kotak (cover),
            // bukan contain dengan ruang kosong di sisi.
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.card),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (widget.aktif)
                      LiveCameraFeed(
                      key: ValueKey('translator_feed_$_cameraFeedKey'),
                      controller: _cameraController,
                      isFrontCamera: _isFrontCamera,
                      onCameraReady: vm.onCameraReady,
                      onError: vm.onCameraError,
                      showErrorCard: false,
                    ),
                    IgnorePointer(
                      child: SizedBox.expand(
                        // Kerangka digambar ulang lewat notifier
                        // sendiri tiap titik baru (~60x/detik),
                        // tanpa membangun ulang seluruh halaman.
                        child: ValueListenableBuilder<
                            List<List<TitikTangan>>>(
                          valueListenable: vm.titikNotifier,
                          builder: (context, titik, _) => CustomPaint(
                            painter: _KerangkaTanganPainter(
                              tangan: titik,
                              cermin: _isFrontCamera,
                              adaHasil: vm.hasil != null,
                              lebarVideo: vm.lebarVideo,
                              tinggiVideo: vm.tinggiVideo,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_cameraPermissionMessage != null &&
                        _cameraController == null &&
                        !vm.bannerDitutup)
                      Center(
                        child: Container(
                          margin: const EdgeInsets.all(AppSpacing.md),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(AppRadius.card),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.close,
                                        color: Colors.white70, size: 20),
                                    tooltip: 'Tutup',
                                    onPressed: vm.tutupBanner,
                                  ),
                                ],
                              ),
                              Text(
                                'Izin Kamera Dibutuhkan',
                                style: AppTypography.titleMd.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                _cameraPermissionMessage!,
                                style: AppTypography.bodyMd
                                    .copyWith(color: Colors.white70),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              ElevatedButton(
                                onPressed: () {
                                  vm.bukaBannerLagi();
                                  setState(() => _cameraFeedKey++);
                                  _requestPermissionAndInitCamera();
                                },
                                child: const Text('Aktifkan Izin Kamera'),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.cardPadding),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: AppColors.outlineVariant),
              ),
              child: Column(
                children: [
                  Text(
                    'Terbaca',
                    style: AppTypography.labelLg.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      vm.hasil ?? '—',
                      maxLines: 1,
                      style: AppTypography.headlineLg.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 96,
                      ),
                    ),
                  ),
                  Text(
                    vm.titikTangan.isEmpty
                        ? vm.status
                        : '${vm.titikTangan.length} tangan terlihat. '
                            'Tunjukkan huruf A-Z atau angka 0-9.',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Membaca huruf A-Z dan angka 0-9. '
              'Bentuk isyarat perlu validasi guru Tuli/GERKATIN.',
              textAlign: TextAlign.center,
              style: AppTypography.labelSm.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

class _KerangkaTanganPainter extends CustomPainter {
  final List<List<TitikTangan>> tangan;
  final bool cermin;
  final bool adaHasil;

  /// Ukuran video kamera asli (piksel). Bingkai kotak tetap dan
  /// gambar kamera dipangkas mengisinya (object-fit: cover,
  /// keputusan Azis 21 Des 2026). Titik MediaPipe (0-1 dari video
  /// penuh) dipetakan dengan transformasi pangkasan yang sama
  /// persis: skala terbesar, gambar terpusat, tepi yang keluar
  /// kotak terpotong. Jadi kerangka tetap menempel di jari walau
  /// sebagian gambar kamera terpangkas.
  final double lebarVideo;
  final double tinggiVideo;
  const _KerangkaTanganPainter({
    required this.tangan,
    required this.cermin,
    required this.adaHasil,
    required this.lebarVideo,
    required this.tinggiVideo,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final garis = Paint()
      ..color = adaHasil ? AppColors.successGreen : Colors.lightBlueAccent
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final titik = Paint()..color = Colors.amber;

    // Pemetaan cover: skala terbesar, gambar terpusat dan
    // tepinya terpangkas kotak — sama persis object-fit: cover.
    var tampilLebar = size.width;
    var tampilTinggi = size.height;
    if (lebarVideo > 0 && tinggiVideo > 0) {
      final skalaLebar = size.width / lebarVideo;
      final skalaTinggi = size.height / tinggiVideo;
      final skala = skalaLebar > skalaTinggi ? skalaLebar : skalaTinggi;
      tampilLebar = lebarVideo * skala;
      tampilTinggi = tinggiVideo * skala;
    }
    final geserX = (size.width - tampilLebar) / 2;
    final geserY = (size.height - tampilTinggi) / 2;

    Offset pos(TitikTangan p) => Offset(
          geserX + (cermin ? 1 - p.x : p.x) * tampilLebar,
          geserY + p.y * tampilTinggi,
        );
    for (final h in tangan) {
      if (h.length < 21) continue;
      for (final k in koneksiTangan) {
        canvas.drawLine(pos(h[k[0]]), pos(h[k[1]]), garis);
      }
      for (final p in h) {
        canvas.drawCircle(pos(p), 4, titik);
      }
      // Debug overlay: ujung jari (4,8,12,16,20) dan pergelangan
      // (0) ditandai lebih besar supaya kelihatan titik benar
      // menempel di jari, tidak miring/terbalik/meleset.
      final ujung = Paint()..color = Colors.white;
      for (final i in const [0, 4, 8, 12, 16, 20]) {
        canvas.drawCircle(pos(h[i]), 5.5, ujung);
        canvas.drawCircle(pos(h[i]), 3.5, titik);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _KerangkaTanganPainter old) =>
      old.tangan != tangan ||
      old.adaHasil != adaHasil ||
      old.cermin != cermin ||
      old.lebarVideo != lebarVideo ||
      old.tinggiVideo != tinggiVideo;
}
