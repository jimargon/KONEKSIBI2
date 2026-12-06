import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'camera_feed_stub.dart'
    if (dart.library.html) 'camera_feed_web.dart' as platform;

/// Widget kamera live universal untuk Flutter Web & Mobile.
/// Mengambil feed fisik kamera perangkat via HTML5 getUserMedia di Web,
/// dan menyediakan fallback yang mulus beserta tombol interaktif minta izin.
class LiveCameraFeed extends StatefulWidget {
  final bool isFrontCamera;
  final Widget? overlay;
  final VoidCallback? onCameraReady;
  final ValueChanged<String>? onError;
  final CameraController? controller;

  /// Penanda dari halaman pemilik: true kalau kartu error kamera
  /// sudah ditutup dari luar (misalnya X di banner halaman
  /// Penerjemah). Satu penanda bersama untuk KEDUA kartu error,
  /// supaya satu ketukan X menutup keduanya — sebelumnya tiap kartu
  /// punya X sendiri-sendiri dan menutup yang satu hanya memunculkan
  /// yang lain.
  final bool errorDismissed;

  /// Dipanggil saat kartu error di dalam feed ini ditutup (X atau
  /// tombol 'Mode Simulasi'), supaya halaman pemilik juga menutup
  /// bannernya.
  final VoidCallback? onDismissError;

  /// Dipanggil saat pengguna mengetuk 'Izinkan Kamera' (coba lagi):
  /// halaman pemilik membuka lagi penanda penutupannya, supaya kalau
  /// kamera gagal lagi, kartu error bisa muncul kembali.
  final VoidCallback? onRetryError;

  const LiveCameraFeed({
    super.key,
    this.isFrontCamera = true,
    this.overlay,
    this.onCameraReady,
    this.onError,
    this.controller,
    this.errorDismissed = false,
    this.onDismissError,
    this.onRetryError,
  });

  @override
  State<LiveCameraFeed> createState() => _LiveCameraFeedState();
}

class _LiveCameraFeedState extends State<LiveCameraFeed> {
  String? _errorMessage;
  bool _dismissedError = false;
  int _retryKey = 0;

  void _handleError(String message) {
    if (mounted) {
      setState(() {
        _errorMessage = message;
      });
      widget.onError?.call(message);
    }
  }

  void _retry() {
    setState(() {
      _errorMessage = null;
      _dismissedError = false;
      _retryKey++;
    });
    // Buka lagi penanda penutupan di halaman pemilik: kalau kamera
    // gagal lagi, kedua kartu error harus boleh muncul kembali.
    widget.onRetryError?.call();
  }

  void _dismissAndSimulate() {
    setState(() {
      _dismissedError = true;
    });
    // Beri tahu halaman pemilik: banner luar juga harus tertutup,
    // kalau tidak yang muncul berikutnya justru banner itu.
    widget.onDismissError?.call();
  }

  Widget _buildCameraPreview(BuildContext context, CameraController controller) {
    final previewSize = controller.value.previewSize;
    if (previewSize == null) {
      return Center(
        child: CameraPreview(controller),
      );
    }

    final isLandscape =
        MediaQuery.maybeOf(context)?.orientation == Orientation.landscape;
    final double sensorLongSide =
        previewSize.width > previewSize.height ? previewSize.width : previewSize.height;
    final double sensorShortSide =
        previewSize.width > previewSize.height ? previewSize.height : previewSize.width;

    final double previewWidth = isLandscape ? sensorLongSide : sensorShortSide;
    final double previewHeight = isLandscape ? sensorShortSide : sensorLongSide;

    return ClipRect(
      child: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: previewWidth,
            height: previewHeight,
            child: CameraPreview(controller),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. Native / Web Camera Video Platform View
        Container(
          color: const Color(0xFF0F172A),
          child: widget.controller != null && widget.controller!.value.isInitialized
              ? _buildCameraPreview(context, widget.controller!)
              : platform.buildCameraFeedPlatformView(
                  key: ValueKey('cam_feed_${widget.isFrontCamera}_$_retryKey'),
                  isFrontCamera: widget.isFrontCamera,
                  onError: _handleError,
                  onCameraReady: () {
                    if (mounted) {
                      setState(() {
                        _errorMessage = null;
                      });
                      widget.onCameraReady?.call();
                    }
                  },
                ),
        ),

        // 2. Custom Overlay (misal skeleton painter, HUD)
        if (widget.overlay != null) widget.overlay!,

        // 3. Error / Permission Card if camera access fails or not permitted
        // Kartu ini juga tunduk pada penanda bersama dari halaman
        // pemilik (widget.errorDismissed): X di banner luar menutup
        // kartu ini juga, bukan cuma bannernya.
        if (_errorMessage != null &&
            !_dismissedError &&
            !widget.errorDismissed)
          Container(
            color: Colors.black.withValues(alpha: 0.85),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 380),
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Tombol X: kartu ini menutupi seluruh viewfinder dan
                    // sebelumnya tidak bisa ditutup sama sekali. Tanpa X,
                    // pengguna yang menutup banner di atasnya tetap melihat
                    // kartu ini dan mengira dialognya tidak tertutup.
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          tooltip: 'Tutup',
                          onPressed: _dismissAndSimulate,
                        ),
                      ],
                    ),
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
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
                      'Kamera Belum Terhubung',
                      style: AppTypography.titleMd.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.onSurface,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      _errorMessage!,
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.onSurfaceVariant,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppRadius.md),
                              ),
                            ),
                            onPressed: _dismissAndSimulate,
                            child: const Text('Mode Simulasi'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.onPrimary,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppRadius.md),
                              ),
                            ),
                            onPressed: _retry,
                            child: const Text('Izinkan Kamera'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
