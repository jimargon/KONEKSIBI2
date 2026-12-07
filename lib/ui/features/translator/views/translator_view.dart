import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:isyarat/data/services/tts_service.dart';
import 'package:isyarat/domain/models/translation_history_item.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';
import 'package:isyarat/ui/core/theme/app_radius.dart';
import 'package:isyarat/ui/core/theme/app_spacing.dart';
import 'package:isyarat/ui/core/theme/app_typography.dart';
import 'package:isyarat/ui/core/widgets/primary_button.dart';
import 'package:isyarat/ui/core/widgets/status_chip.dart';
import 'package:isyarat/ui/core/widgets/notification_bottom_sheet.dart';
import 'package:isyarat/ui/core/widgets/camera_feed/camera_feed_view.dart';
import 'package:isyarat/ui/features/practice/widgets/hand_skeleton_painter.dart';
import 'package:isyarat/ui/features/profile/views/profile_view.dart';
import 'package:isyarat/ui/features/translator/view_models/translator_view_model.dart';

class TranslatorView extends StatelessWidget {
  final VoidCallback? onOpenProfile;

  const TranslatorView({super.key, this.onOpenProfile});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<TranslatorViewModel>(
      create: (ctx) => TranslatorViewModel(
        ttsService: ctx.read<TtsService>(),
      ),
      child: _TranslatorContent(onOpenProfile: onOpenProfile),
    );
  }
}

class _TranslatorContent extends StatefulWidget {
  final VoidCallback? onOpenProfile;

  const _TranslatorContent({this.onOpenProfile});

  @override
  State<_TranslatorContent> createState() => _TranslatorContentState();
}

class _TranslatorContentState extends State<_TranslatorContent>
    with WidgetsBindingObserver {
  CameraController? _cameraController;
  List<CameraDescription> _availableCameras = [];
  bool _isCameraInitializing = false;
  String? _cameraPermissionMessage;
  // Banner izin kamera bisa ditutup (X) supaya tidak menutupi tombol
  // di bawahnya pada layar kecil. Penutupan ini MELEKAT selama
  // halaman ini hidup: alur izin yang jalan ulang (misalnya saat
  // aplikasi kembali aktif) TIDAK boleh membukanya lagi — sebelumnya
  // pesan izin yang berubah (ditolak -> ditolak permanen) me-reset
  // penanda ini sehingga banner muncul lagi walau sudah ditutup.
  // Hanya tombol "Aktifkan Izin Kamera" yang boleh membukanya lagi.
  bool _bannerDismissed = false;
  // Penghitung untuk memaksa LiveCameraFeed dipasang ulang saat
  // pengguna mencoba lagi: platform view web hanya memanggil
  // getUserMedia di initState, jadi tanpa remount, kamera tidak
  // akan dicoba lagi walau izin sudah diubah di browser.
  int _cameraFeedKey = 0;
  bool _isFrontCamera = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<TranslatorViewModel>().startSession();
        _requestPermissionAndInitCamera();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final cameraController = _cameraController;
    if (cameraController == null || !cameraController.value.isInitialized) {
      if (state == AppLifecycleState.resumed && _cameraPermissionMessage != null) {
        _requestPermissionAndInitCamera();
      }
      return;
    }

    if (state == AppLifecycleState.inactive) {
      cameraController.dispose();
      _cameraController = null;
    } else if (state == AppLifecycleState.resumed) {
      _requestPermissionAndInitCamera();
    }
  }

  Future<void> _requestPermissionAndInitCamera() async {
    if (_isCameraInitializing) return;
    _isCameraInitializing = true;

    try {
      var status = await Permission.camera.request();
      if (status.isGranted) {
        final cameras = await availableCameras();
        _availableCameras = cameras;
        if (cameras.isNotEmpty && mounted) {
          final camera = cameras.firstWhere(
            (c) => _isFrontCamera
                ? c.lensDirection == CameraLensDirection.front
                : c.lensDirection == CameraLensDirection.back,
            orElse: () => cameras.first,
          );

          await _cameraController?.dispose();
          final controller = CameraController(
            camera,
            ResolutionPreset.medium,
            enableAudio: false,
          );

          await controller.initialize();
          if (mounted) {
            setState(() {
              _cameraController = controller;
              _cameraPermissionMessage = null;
            });
            context.read<TranslatorViewModel>().onCameraReady();
          }
        }
      } else if (status.isPermanentlyDenied) {
        // Jangan buka Pengaturan otomatis dan jangan tampilkan SnackBar:
        // banner di dalam kolom bisa ditutup (X) oleh pengguna.
        if (mounted) {
          setState(() {
            const newMessage =
                'Izin kamera ditolak secara permanen. Silakan aktifkan izin manual dari Pengaturan.';
            // Pesan boleh diperbarui, tapi penutupan banner MELEKAT:
            // jangan buka lagi banner yang sudah ditutup pengguna hanya
            // karena pesannya berubah (misalnya alur izin jalan ulang
            // dan status berubah dari ditolak menjadi ditolak permanen).
            _cameraPermissionMessage = newMessage;
          });
          context.read<TranslatorViewModel>().onCameraError(
            'Izin kamera ditolak secara permanen.',
          );
        }
      } else {
        if (mounted) {
          setState(() {
            const newMessage =
                'Izin kamera dibutuhkan untuk memakai Penerjemah.';
            // Sama seperti di atas: penutupan banner melekat, pesan
            // hanya diperbarui tanpa membuka lagi banner yang ditutup.
            _cameraPermissionMessage = newMessage;
          });
          context.read<TranslatorViewModel>().onCameraError(
            'Izin kamera dibutuhkan untuk memakai Penerjemah.',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        context.read<TranslatorViewModel>().onCameraError(e.toString());
      }
    } finally {
      _isCameraInitializing = false;
    }
  }

  /// Menutup banner izin kamera (dari X). Dipanggil saat pointer
  /// MENYENTUH X (Listener.onPointerDown) DAN saat ketukan X selesai
  /// (onPressed) — jadi banner tertutup walau ketukan pertama "tidak
  /// jadi": platform view kamera di Web (HtmlElementView video) kadang
  /// menelan pointer-up sehingga gesture tap tidak pernah selesai dan
  /// ketukan pertama terasa tidak menutup apa-apa. Penutupan juga
  /// dicatat di view model supaya melekat walau State tampilan dibuat
  /// ulang. Idempotent: menutup banner yang sudah tertutup tidak
  /// melakukan apa-apa.
  void _dismissCameraBanner() {
    if (!mounted || _bannerDismissed) return;
    setState(() => _bannerDismissed = true);
    try {
      context.read<TranslatorViewModel>().dismissCameraBanner();
    } catch (_) {}
  }

  /// Coba lagi izin kamera dari tombol "Aktifkan Izin Kamera" di
  /// banner: satu-satunya jalan yang boleh membuka lagi banner yang
  /// sudah ditutup. Feed dipasang ulang (key baru) supaya platform
  /// view web memanggil getUserMedia lagi.
  Future<void> _retryCameraPermission() async {
    if (mounted) {
      setState(() {
        _bannerDismissed = false;
        _cameraFeedKey++;
      });
      try {
        context.read<TranslatorViewModel>().resetCameraBannerDismissed();
      } catch (_) {}
    }
    await _requestPermissionAndInitCamera();
  }

  Future<void> _toggleCamera() async {
    _isFrontCamera = !_isFrontCamera;
    context.read<TranslatorViewModel>().toggleCamera();
    if (_availableCameras.isNotEmpty) {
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
          });
        }
      } catch (e) {
        if (mounted) {
          context.read<TranslatorViewModel>().onCameraError(e.toString());
        }
      }
    }
  }

  Future<void> _toggleFlash() async {
    context.read<TranslatorViewModel>().toggleFlash();
    if (_cameraController != null && _cameraController!.value.isInitialized) {
      try {
        final isTorch = _cameraController!.value.flashMode == FlashMode.torch;
        await _cameraController!.setFlashMode(
          isTorch ? FlashMode.off : FlashMode.torch,
        );
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    super.dispose();
  }

  void _showCameraGuide(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadius.bottomSheetRadius,
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 48,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outlineSoft,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                const Icon(Icons.help_outline, color: AppColors.primary),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Panduan Posisi Kamera',
                  style: AppTypography.headlineMd,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _guideItem(
              icon: Icons.wb_sunny_outlined,
              title: 'Cahaya Cukup',
              desc:
                  'Pastikan ruangan terang dan telapak tangan tidak menghasilkan bayangan tebal.',
            ),
            const SizedBox(height: AppSpacing.sm),
            _guideItem(
              icon: Icons.aspect_ratio_outlined,
              title: 'Jarak 0.5 - 1 Meter',
              desc:
                  'Tangan dan pergelangan tangan harus terlihat utuh di dalam kotak panduan reticle.',
            ),
            const SizedBox(height: AppSpacing.sm),
            _guideItem(
              icon: Icons.wallpaper_outlined,
              title: 'Latar Belakang Netral',
              desc:
                  'Hindari latar belakang yang bergerak atau berpola sewarna dengan kulit tangan.',
            ),
            const SizedBox(height: AppSpacing.sm),
            _guideItem(
              icon: Icons.pan_tool_outlined,
              title: 'Gerakan Alami BISINDO',
              desc:
                  'Bentuk isyarat dengan rileks dan stabil selama 1-2 detik agar AI memproses dengan presisi.',
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: 'Mengerti, Kembali ke Kamera',
              icon: Icons.check,
              onPressed: () => Navigator.pop(ctx),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }

  Widget _guideItem({
    required IconData icon,
    required String title,
    required String desc,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primaryContainer,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTypography.labelLg),
              const SizedBox(height: 2),
              Text(
                desc,
                style: AppTypography.bodyMd
                    .copyWith(color: AppColors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<TranslatorViewModel>();
    final camera = vm.cameraState;
    // True hanya kalau preview kamera perangkat benar-benar sudah
    // terbuka. Kalau false, yang terlihat di viewfinder bukan gambar
    // kamera live: hanya kotak gelap + kerangka tangan contoh dari
    // simulasi (lihat komentar di CustomPaint di bawah).
    final isCameraLive =
        _cameraController != null &&
        _cameraController!.value.isInitialized;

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
          IconButton(
            icon: const Icon(Icons.notifications_none),
            tooltip: 'Notifikasi',
            onPressed: () => showNotificationsModal(context),
          ),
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
                      MaterialPageRoute(
                        builder: (_) => const ProfileView(),
                      ),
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
            // Top Controls Bar
            Row(
              children: [
                Flexible(
                  child: InkWell(
                    onTap: () {
                      vm.toggleOfflineMode();
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            vm.isOfflineMode
                                ? 'Mode Offline dipilih, tapi belum ada model offline yang terpasang — deteksi belum bisa jalan.'
                                : 'Mode Online aktif: hasil dari server (kalau server terhubung)',
                          ),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: Tooltip(
                      message: vm.isOfflineMode
                          ? 'Mode Offline dipilih, tapi belum ada model yang terpasang. Ketuk untuk beralih ke Mode Online.'
                          : 'Mode Online aktif: hasil dari server. Ketuk untuk beralih ke Mode Offline.',
                      child: OverlayBadgeChip(
                        label: vm.modePillLabel,
                        dotColor: vm.isOfflineMode
                            ? AppColors.successGreen
                            : AppColors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 40, minHeight: 40),
                  icon: Icon(
                    camera.isFlashOn ? Icons.flash_on : Icons.flash_off,
                    color: camera.isFlashOn ? Colors.amber : AppColors.outline,
                  ),
                  tooltip: camera.isFlashOn
                      ? 'Lampu Kilat: Aktif'
                      : 'Lampu Kilat: Nonaktif',
                  onPressed: _toggleFlash,
                ),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 40, minHeight: 40),
                  icon: const Icon(Icons.flip_camera_ios_outlined),
                  tooltip: 'Ganti Kamera',
                  onPressed: _toggleCamera,
                ),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 40, minHeight: 40),
                  icon: const Icon(Icons.help_outline),
                  tooltip: 'Panduan Posisi',
                  onPressed: () => _showCameraGuide(context),
                ),
              ],
            ),
            if (vm.modelErrorMessage != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.secondaryFixed.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.secondary.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 16,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        vm.modelErrorMessage!,
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.secondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),

            // Camera Viewfinder Box
            Container(
              height: 380,
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(AppRadius.card),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.card),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Live camera hardware feed (web & mobile)
                    LiveCameraFeed(
                      key: ValueKey(
                          'translator_live_camera_feed_$_cameraFeedKey'),
                      controller: _cameraController,
                      isFrontCamera: camera.isFrontCamera,
                      onCameraReady: vm.onCameraReady,
                      onError: vm.onCameraError,
                      // Feed TIDAK menampilkan kartu errornya sendiri:
                      // banner di halaman ini jadi SATU-SATUNYA kartu
                      // error kamera, supaya satu ketukan X menutup
                      // semuanya dan tidak ada kartu kedua di belakangnya.
                      showErrorCard: false,
                    ),

                    // Kerangka tangan CONTOH (simulasi), bukan hasil baca
                    // kamera asli: GestureDetectionService selalu jalan
                    // dalam mode simulasi (_processFrameSimulation membuat
                    // 21 landmark dari rumus) di mode Online maupun
                    // Offline, jadi kerangka ini tampil walau kamera
                    // belum live. Jangan diklaim sebagai deteksi live.
                    // IgnorePointer: CustomPaint tanpa child menelan semua
                    // ketukan di areanya — sebelumnya ia dilukis DI ATAS
                    // banner dan menutupi tombol X, sehingga X terlihat
                    // tapi tidak bisa diketuk. Banner sendiri sekarang
                    // juga dilukis setelah lapisan ini.
                    IgnorePointer(
                      child: CustomPaint(
                        painter: HandSkeletonPainter(
                          skeletonData: camera.currentSkeleton,
                          isMatched: camera.isGestureMatched,
                        ),
                      ),
                    ),

                    if (_cameraPermissionMessage != null &&
                        _cameraController == null &&
                        !_bannerDismissed &&
                        !vm.cameraBannerDismissed)
                      Center(
                        child: Container(
                          margin: const EdgeInsets.all(AppSpacing.md),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(AppRadius.card),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Seluruh baris atas banner bisa diketuk
                              // untuk menutup (area ketuk lebar, bukan
                              // cuma ikon 20px): satu ketukan di mana pun
                              // di baris ini menutup dialog. X sendiri
                              // menutup saat pointer menyentuh (bukan
                              // saat ketukan selesai) — lihat
                              // _dismissCameraBanner.
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _dismissCameraBanner,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Listener(
                                      onPointerDown: (_) =>
                                          _dismissCameraBanner(),
                                      child: IconButton(
                                        icon: const Icon(
                                          Icons.close,
                                          color: Colors.white70,
                                          size: 20,
                                        ),
                                        tooltip: 'Tutup',
                                        onPressed: _dismissCameraBanner,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: 52,
                                height: 52,
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.videocam_off_outlined,
                                  color: AppColors.primary,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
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
                                style: AppTypography.bodyMd.copyWith(
                                  color: Colors.white70,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: AppColors.onPrimary,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.md),
                                  ),
                                ),
                                onPressed: _retryCameraPermission,
                                child: const Text('Aktifkan Izin Kamera'),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Top Viewfinder Badges
                    Positioned(
                      top: 12,
                      left: 12,
                      right: 12,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'BISINDO • Tangan Kanan',
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodyMd.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'FPS ${camera.fps}',
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.secondary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Label contoh — tampil hanya saat preview kamera asli
                    // belum live, supaya pengguna tidak mengira kerangka
                    // tangan contoh di viewfinder adalah kamera live.
                    // Berlaku di mode Online maupun Offline.
                    if (!isCameraLive)
                      Positioned(
                        top: 56,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Contoh isyarat — bukan kamera live',
                              style: AppTypography.labelSm.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Frozen Overlay Notice
                    if (vm.isFrozen)
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.pause, color: Colors.amber, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                'Frame Dijeda (Freeze)',
                                style: AppTypography.labelMd.copyWith(
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Bottom Floating Controls within Viewfinder
                    Positioned(
                      bottom: 12,
                      left: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Segmented Mode Switcher
                            Flexible(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: _modeOption(
                                      label: 'Kata Tunggal',
                                      isSelected: !vm.isSentenceMode,
                                      onTap: () => vm.setSentenceMode(false),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: _modeOption(
                                      label: 'Kalimat',
                                      isSelected: vm.isSentenceMode,
                                      onTap: () => vm.setSentenceMode(true),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                      minWidth: 36, minHeight: 36),
                                  icon: Icon(
                                    vm.isFrozen ? Icons.play_arrow : Icons.pause,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                  tooltip: vm.isFrozen ? 'Lanjutkan' : 'Jeda Frame',
                                  onPressed: vm.togglePause,
                                ),
                                IconButton(
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                      minWidth: 36, minHeight: 36),
                                  icon: const Icon(Icons.refresh,
                                      color: Colors.white, size: 20),
                                  tooltip: 'Reset Buffer',
                                  onPressed: vm.clearBuffer,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            // Keterangan jujur di bawah viewfinder (mode Online maupun
            // Offline): kerangka tangan yang digambar di atas adalah
            // contoh simulasi, bukan hasil pembacaan kamera asli.
            Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 14,
                  color: AppColors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Kerangka tangan contoh (simulasi) — bukan hasil baca kamera asli.',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            // Live Translation HUD Card
            Container(
              padding: const EdgeInsets.all(AppSpacing.cardPadding),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: AppColors.outlineVariant),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0A000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Hasil Terjemahan Langsung',
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLg.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          vm.currentConfidence > 0
                              ? 'Akurasi ${(vm.currentConfidence * 100).toInt()}%'
                              : 'Akurasi —',
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.primaryDark,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    vm.currentWord == '...' ? 'Belum ada hasil' : vm.currentWord,
                    style: AppTypography.headlineLg.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    vm.currentContextSentence,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: vm.currentConfidence.clamp(0.0, 1.0),
                      backgroundColor: AppColors.surfaceContainer,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        vm.currentConfidence >= 0.8
                            ? AppColors.successGreen
                            : AppColors.secondary,
                      ),
                      minHeight: 6,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              backgroundColor: AppColors.surface,
                              side: const BorderSide(
                                color: AppColors.primary,
                                width: 1.5,
                              ),
                              shape: const RoundedRectangleBorder(
                                borderRadius: AppRadius.pillRadius,
                              ),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            icon: const Icon(Icons.volume_up, size: 18),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                vm.isSpeaking ? 'Memutar...' : 'Bicara (TTS)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelMd.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            // Tombol tetap aktif walau belum ada hasil: kalau
                            // ditekan tanpa hasil, beri tahu jujur ("Belum ada
                            // hasil...") — sebelumnya tombol ini nonaktif
                            // diam-diam saat hasil kosong.
                            onPressed: vm.isSpeaking
                                ? null
                                : () async {
                                    final ok = await vm.speakText(
                                      vm.currentWord,
                                    );
                                    if (!ok && context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            vm.currentWord == '...'
                                                ? 'Belum ada hasil terjemahan untuk dibacakan.'
                                                : 'Suara belum tersedia di perangkat ini.',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              backgroundColor: AppColors.surface,
                              side: const BorderSide(
                                color: AppColors.primary,
                                width: 1.5,
                              ),
                              shape: const RoundedRectangleBorder(
                                borderRadius: AppRadius.pillRadius,
                              ),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            icon: const Icon(Icons.copy, size: 18),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Salin Teks',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelMd.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            onPressed: vm.currentWord == '...'
                                ? null
                                : () => vm.copyText(context, vm.currentWord),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      IconButton.filledTonal(
                        icon: const Icon(Icons.bookmark_add_outlined),
                        tooltip: 'Simpan ke Riwayat',
                        onPressed: vm.addCurrentToHistory,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Session History Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Riwayat Terjemahan Sesi Ini (${vm.history.length})',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: AppTypography.titleLg,
                    ),
                  ),
                ),
                if (vm.history.isNotEmpty) ...[
                  const SizedBox(width: AppSpacing.sm),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: vm.clearHistory,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Bersihkan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.xs),

            if (vm.history.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'Belum ada riwayat terjemahan pada sesi ini',
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: vm.history.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (ctx, index) {
                  final item = vm.history[index];
                  return _historyTile(context, vm, item);
                },
              ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  Widget _modeOption({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: AppTypography.labelSm.copyWith(
            color: isSelected ? Colors.white : Colors.white70,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _historyTile(
    BuildContext context,
    TranslatorViewModel vm,
    TranslationHistoryItem item,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => _showHistoryDetail(context, vm, item),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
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
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            item.word,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelLg.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${(item.confidence * 100).toInt()}%',
                            maxLines: 1,
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.primaryDark,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.contextSentence,
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: const Icon(Icons.volume_up_outlined, size: 20),
                color: AppColors.primary,
                tooltip: 'Putar Suara',
                onPressed: () async {
                  final ok = await vm.speakText(item.word);
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Suara belum tersedia di perangkat ini.'),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(width: 4),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: const Icon(Icons.copy_outlined, size: 18),
                color: AppColors.onSurfaceVariant,
                tooltip: 'Salin Teks Lengkap',
                onPressed: () {
                  final textToCopy = item.contextSentence.isNotEmpty
                      ? '${item.word} - ${item.contextSentence}'
                      : item.word;
                  vm.copyText(context, textToCopy);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Menampilkan detail riwayat terjemahan secara lengkap saat baris diketuk
  void _showHistoryDetail(
    BuildContext context,
    TranslatorViewModel vm,
    TranslationHistoryItem item,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    item.word,
                    style: AppTypography.headlineMd.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Akurasi ${(item.confidence * 100).toInt()}%',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            const Divider(),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Arti & Konteks Kalimat Lengkap:',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.onSurfaceVariant,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              item.contextSentence.isNotEmpty
                  ? item.contextSentence
                  : item.word,
              style: AppTypography.bodyLg.copyWith(
                color: AppColors.onSurface,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.volume_up, size: 18),
                    label: const Text('Bicara'),
                    onPressed: () async {
                      final ok = await vm.speakText(
                        item.contextSentence.isNotEmpty
                            ? item.contextSentence
                            : item.word,
                      );
                      if (!ok && ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Suara belum tersedia di perangkat ini.',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Salin Lengkap'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                    ),
                    onPressed: () {
                      final fullText = item.contextSentence.isNotEmpty
                          ? '${item.word} - ${item.contextSentence}'
                          : item.word;
                      vm.copyText(context, fullText);
                      Navigator.pop(ctx);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
