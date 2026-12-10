import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import '../../../../domain/models/sign.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/primary_button.dart';
import '../view_models/sign_detail_view_model.dart';

/// Layar Detail Kamus Isyarat BISINDO (Stitch Screen ID: 4bbca56b92a7458dbf3927a749474e2e)
class SignDetailView extends StatefulWidget {
  final Sign sign;
  final VoidCallback? onOpenPracticeCamera;

  const SignDetailView({
    super.key,
    required this.sign,
    this.onOpenPracticeCamera,
  });

  @override
  State<SignDetailView> createState() => _SignDetailViewState();
}

class _SignDetailViewState extends State<SignDetailView> {
  VideoPlayerController? _videoController;
  bool _videoReady = false;
  // Pesan kalau video gagal dimuat (misalnya URL di database salah):
  // ditampilkan di bilah pemutar, bukan disembunyikan.
  String? _videoError;

  // True selama video masih dimuat: ketukan pada media sebelum siap
  // memicu _initVideo() lagi (lihat GestureDetector di bawah) — tanpa
  // penjaga ini, ketukan cepat bisa membuat dua controller sekaligus.
  bool _isVideoInitializing = false;

  /// Posisi pointer-down di area video (kunci: id pointer).
  /// Dipakai Listener pada area video supaya ketukan tetap putar/jeda
  /// walau ditelan elemen <video> DOM di Flutter web (lihat komentar
  /// pada Listener di bawah).
  final Map<int, Offset> _videoPointerDown = {};

  /// Waktu putar/jeda terakhir: satu ketukan fisik bisa sampai lewat
  /// dua jalur (Listener area video + GestureDetector) — yang kedua
  /// diabaikan kalau < 200 ms (pola yang sama seperti tombol aksi kuis).
  DateTime? _lastToggleAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SignDetailViewModel>().init(widget.sign);
    });
    _initVideo();
  }

  /// Putar/jeda video — SATU jalur untuk semua kontrol (tombol play
  /// di bilah bawah, ketukan pada video, dan pilihan kecepatan).
  /// Status putar dibaca dari controller video itu sendiri
  /// (value.isPlaying) supaya ikon play/pause di bilah bawah selalu
  /// cocok dengan keadaan video yang sebenarnya.
  ///
  /// Akar masalah spinner macet: sebelumnya status "sedang putar"
  /// dicatat dulu (setPlaying(true)) SEBELUM play() selesai, dan
  /// play() dipanggil tanpa await / try-catch. Kalau play() macet
  /// (mis. video sudah di frame akhir klip yang sangat pendek, atau
  /// jaringan tersendat), statusnya tidak sinkron: tombol play besar
  /// hilang, bilah bawah menampilkan ikon pause, spinner buffering
  /// tampil tanpa pesan error dan tanpa jalan pemulihan — ketukan
  /// pertama untuk pulih pun tidak terlihat ada efeknya. Sekarang
  /// play() ditunggu sampai selesai; kalau gagal, status dikembalikan
  /// ke jeda dan muncul pesan singkat supaya kegagalan terlihat.
  ///
  /// Satu ketukan fisik bisa sampai lewat dua jalur (Listener area
  /// video + GestureDetector di bawah): yang kedua diabaikan kalau
  /// < 200 ms (pola yang sama seperti tombol aksi kuis).
  Future<void> _togglePlay() async {
    final controller = _videoController;
    if (controller == null) return;
    final now = DateTime.now();
    if (_lastToggleAt != null &&
        now.difference(_lastToggleAt!).inMilliseconds < 200) {
      return;
    }
    _lastToggleAt = now;
    final viewModel = context.read<SignDetailViewModel>();
    // Status putar dibaca dari controller (keadaan video yang
    // sebenarnya), bukan dari flag view model yang bisa tidak
    // sinkron kalau play() gagal.
    if (controller.value.isPlaying) {
      try {
        await controller.pause();
      } catch (_) {
        // Gagal jeda: biarkan apa adanya, jangan ubah status.
        return;
      }
      viewModel.setPlaying(false);
    } else {
      try {
        await controller.play();
      } catch (_) {
        // Gagal putar: JANGAN catat "sedang putar". Tampilkan pesan
        // singkat supaya kegagalan terlihat — sebelumnya diam-diam
        // macet dengan spinner tanpa tombol coba lagi.
        viewModel.setPlaying(false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Video gagal diputar — ketuk lagi'),
              duration: Duration(seconds: 2),
            ),
          );
        }
        return;
      }
      viewModel.setPlaying(true);
    }
  }

  /// Aksi ketukan pada area video — dipakai Listener (cadangan) dan
  /// GestureDetector di bawah: sebelum video siap, ketukan memicu
  /// pemuatan video (bukan diam); sesudah siap, ketukan putar/jeda
  /// seperti biasa.
  void _onVideoTapped() {
    if (_videoController == null) {
      setState(() => _videoError = null);
      _initVideo();
    } else {
      _togglePlay();
    }
  }

  /// Video isyarat dari database (video_url, Supabase Storage).
  /// Kalau tidak ada video, media menampilkan gambar; kalau gambar
  /// juga tidak ada, tampil placeholder 'Gambar belum tersedia'.
  Future<void> _initVideo() async {
    final url = widget.sign.videoUrl;
    if (url == null || url.isEmpty) return;
    if (_isVideoInitializing || _videoController != null) return;
    _isVideoInitializing = true;
    try {
      final controller = VideoPlayerController.networkUrl(Uri.parse(url));
      await controller.initialize();
      controller.setLooping(true);
      controller.setVolume(0.0);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _videoController = controller;
        _videoReady = true;
      });
      // Coba putar otomatis (tanpa suara, berulang): halaman detail
      // memang untuk MELIHAT gerakan isyarat, jadi video yang diam
      // di frame awal terlihat rusak. Kalau browser memblokir
      // putar-otomatis, diam-diam tetap jeda — tombol play besar di
      // tengah video dan ketukan pada video tetap bisa memutarnya.
      try {
        await controller.play();
        if (!mounted) return;
        context.read<SignDetailViewModel>().setPlaying(true);
      } catch (_) {
        // Putar-otomatis diblokir: biarkan jeda, pengguna ketuk play.
      }
    } catch (e) {
      // Video gagal dimuat: JANGAN diam-diam. Catat ke log dan
      // tampilkan pesan di bilah pemutar, supaya kegagalan data/URL
      // terlihat — sebelumnya catch (_) kosong membuat video yang
      // gagal terlihat seperti gambar diam tanpa tombol apa-apa.
      // (URL video TERIMA KASIH yang pakai spasi sudah diperbaiki di
      // supabase_schema_demo.sql; pesan ini berguna kalau URL di
      // database masih salah atau Storage sedang bermasalah.)
      debugPrint('Video ${widget.sign.label} gagal dimuat ($url): $e');
      if (mounted) {
        setState(() => _videoError = 'Video gagal dimuat');
      }
    } finally {
      _isVideoInitializing = false;
    }
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<SignDetailViewModel>();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Detail Kamus Isyarat',
          style: AppTypography.titleLg.copyWith(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: Icon(
              viewModel.isBookmarked ? Icons.bookmark : Icons.bookmark_border,
              color: viewModel.isBookmarked ? AppColors.secondary : AppColors.onSurfaceVariant,
            ),
            tooltip: 'Simpan Kosakata',
            onPressed: () => viewModel.toggleBookmark(),
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Bagikan',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Tautan isyarat "${widget.sign.label}" disalin.')),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Word Header Card
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.onSurface.withValues(alpha: 0.04),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.verified, size: 16, color: AppColors.primary),
                                      const SizedBox(width: 4),
                                      Text(
                                        'BISINDO Standar Nasional',
                                        style: AppTypography.labelSm.copyWith(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.sign.label.toUpperCase(),
                                    style: AppTypography.headlineLg.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              _buildPillTag(widget.sign.kategori ?? 'Umum', Icons.diversity_3, AppColors.primary),
                              _buildPillTag('Tingkat: ${widget.sign.levelKesulitan ?? 'Pemula'}', Icons.workspace_premium, AppColors.secondary),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 2. Gesture Media Viewport Container
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.onSurface.withValues(alpha: 0.05),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // Video canvas with Skeleton overlay
                          ClipRRect(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Rasio viewport mengikuti media yang tampil:
                                // video 16:9 memakai rasio aslinya supaya
                                // seluruh frame terlihat tanpa terpotong,
                                // foto 4:3 (640x480) memakai 4/3.
                                // Ketuk video untuk putar/jeda — sebelumnya
                                // area video tidak bisa diketuk sama sekali:
                                // satu-satunya kontrol putar adalah ikon
                                // kecil di bilah bawah. Wajar kalau video
                                // dikira rusak. Detector ini hanya membungkus
                                // area media (bukan seluruh Stack) supaya
                                // tombol cermin di atas dan bilah bawah
                                // tidak ikut ketukan ganda. (Tombol putar
                                // lambat oranye di header sudah dihapus:
                                // pilihan kecepatan 0.5x/0.75x/1.0x di
                                // bilah bawah sudah mencakup fungsinya.)
                                Listener(
                                  // Cadangan GestureDetector: di Flutter
                                  // web, VideoPlayer dirender sebagai
                                  // elemen <video> DOM, dan ketukan yang
                                  // mendarat tepat di frame video bisa
                                  // ditelan elemen itu tanpa pernah sampai
                                  // ke GestureDetector — inilah yang diduga
                                  // membuat ketuk-jeda video A gagal (2
                                  // percobaan). Listener membaca pointer
                                  // mentah di luar arena gesture, jadi
                                  // ketukan tetap tertangkap. Satu ketukan
                                  // fisik bisa sampai lewat dua jalur
                                  // (Listener ini + GestureDetector di
                                  // bawah); yang kedua diabaikan oleh jeda
                                  // 200 ms di _togglePlay. Pointer yang
                                  // dibatalkan tetap dihitung ketukan kalau
                                  // tidak jauh dari posisi turunnya (pola
                                  // yang sama seperti tombol aksi kuis).
                                  onPointerDown: (event) {
                                    _videoPointerDown[event.pointer] =
                                        event.position;
                                  },
                                  onPointerUp: (event) {
                                    final down = _videoPointerDown
                                        .remove(event.pointer);
                                    if (down == null) return;
                                    if ((event.position - down).distance <
                                        24) {
                                      _onVideoTapped();
                                    }
                                  },
                                  onPointerCancel: (event) {
                                    final down = _videoPointerDown
                                        .remove(event.pointer);
                                    if (down == null) return;
                                    if ((event.position - down).distance <
                                        24) {
                                      _onVideoTapped();
                                    }
                                  },
                                  child: GestureDetector(
                                    // Sebelum video siap, ketukan memicu
                                    // pemuatan video (bukan diam); sesudah
                                    // siap, ketukan putar/jeda seperti biasa.
                                    onTap: _onVideoTapped,
                                    child: AspectRatio(
                                      aspectRatio: _videoReady &&
                                              _videoController != null
                                          ? _videoController!.value.aspectRatio
                                          : 4 / 3,
                                      child: Container(
                                        color: Colors.black87,
                                        child: Transform(
                                          alignment: Alignment.center,
                                          transform: Matrix4.diagonal3Values(
                                            viewModel.isMirrored ? -1.0 : 1.0,
                                            1.0,
                                            1.0,
                                          ),
                                          child: _buildSignMedia(widget.sign),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),

                                // Selama video dimuat: penanda loading —
                                // sebelumnya hanya foto diam tanpa tombol
                                // apa pun, jadi video terlihat rusak dan
                                // tombol play besar pun belum muncul.
                                if (widget.sign.videoUrl != null &&
                                    widget.sign.videoUrl!.isNotEmpty &&
                                    _videoController == null &&
                                    _videoError == null)
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      child: Center(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const SizedBox(
                                              width: 40,
                                              height: 40,
                                              child: CircularProgressIndicator(
                                                color: Colors.white,
                                                strokeWidth: 3,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              'Memuat video…',
                                              style: AppTypography.labelMd
                                                  .copyWith(
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                // Tombol play besar di tengah video saat
                                // jeda — penanda yang jelas bahwa ini
                                // video yang bisa diputar, bukan foto diam.
                                // IgnorePointer: ketukan diteruskan ke
                                // GestureDetector pada area media di atas.
                                if (_videoReady &&
                                    _videoController != null &&
                                    !viewModel.isPlaying)
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      child: Center(
                                        child: Container(
                                          width: 64,
                                          height: 64,
                                          decoration: BoxDecoration(
                                            color: Colors.black.withValues(
                                              alpha: 0.55,
                                            ),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.play_arrow,
                                            color: Colors.white,
                                            size: 40,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                // Top overlay: hanya tombol cermin (tidak ada
                                // lagi klaim 'Tutor Terverifikasi' yang belum
                                // terbukti).
                                Positioned(
                                  top: 10,
                                  left: 12,
                                  right: 12,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      ActionChip(
                                        avatar: const Icon(Icons.flip, size: 16, color: Colors.white),
                                        label: Text(
                                          viewModel.isMirrored ? 'Mode Normal' : 'Mode Cermin',
                                          style: AppTypography.labelSm.copyWith(color: Colors.white),
                                        ),
                                        backgroundColor: Colors.black.withValues(alpha: 0.65),
                                        shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
                                        onPressed: () => viewModel.toggleMirror(),
                                      ),
                                    ],
                                  ),
                                ),

                                // Live tracking skeleton points overlay
                                Positioned(
                                  bottom: 12,
                                  left: 12,
                                  right: 12,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.75),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            IconButton(
                                              icon: Icon(
                                                viewModel.isPlaying ? Icons.pause : Icons.play_arrow,
                                                color: Colors.white,
                                              ),
                                              // Kalau tidak ada video (misalnya
                                              // HALO: video_url NULL di database),
                                              // tombol play dimatikan — jangan
                                              // tampilkan player hitam yang
                                              // ikonnya berubah jadi Pause tapi
                                              // tidak memutar apa-apa.
                                              onPressed: _videoController == null
                                                  ? null
                                                  : _togglePlay,
                                            ),
                                            if (_videoController != null)
                                              ValueListenableBuilder<VideoPlayerValue>(
                                                valueListenable: _videoController!,
                                                builder: (context, value, _) {
                                                  return Text(
                                                    '${_formatDuration(value.position)} / ${_formatDuration(value.duration)}',
                                                    style: AppTypography.labelSm.copyWith(color: Colors.white70),
                                                  );
                                                },
                                              )
                                            else if (_videoError != null)
                                              GestureDetector(
                                                onTap: () {
                                                  setState(
                                                    () => _videoError = null,
                                                  );
                                                  _initVideo();
                                                },
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      Icons.error_outline,
                                                      color: Colors.white70,
                                                      size: 16,
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Flexible(
                                                      child: Text(
                                                        'Video gagal dimuat — ketuk untuk coba lagi',
                                                        style: AppTypography.labelSm.copyWith(
                                                          color: Colors.white70,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              )
                                            else
                                              Text(
                                                _isVideoInitializing
                                                    ? 'Memuat video…'
                                                    : 'Video belum tersedia',
                                                style: AppTypography.labelSm.copyWith(color: Colors.white70),
                                              ),
                                          ],
                                        ),
                                        Row(
                                          children: ['0.5x', '0.75x', '1.0x'].map((spd) {
                                            final isSelected = viewModel.speed == spd;
                                            return GestureDetector(
                                              onTap: () {
                                                viewModel.setSpeed(spd);
                                                final rate = double.tryParse(
                                                      spd.replaceAll('x', ''),
                                                    ) ??
                                                    1.0;
                                                _videoController?.setPlaybackSpeed(rate);
                                                // Memilih kecepatan saat video
                                                // jeda juga memutar videonya.
                                                if (_videoController != null &&
                                                    !viewModel.isPlaying) {
                                                  _togglePlay();
                                                }
                                              },
                                              child: Container(
                                                margin: const EdgeInsets.only(left: 4),
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: isSelected ? AppColors.primary : Colors.transparent,
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  spd,
                                                  style: AppTypography.labelSm.copyWith(
                                                    color: isSelected ? Colors.white : Colors.white70,
                                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                                  ),
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 3. Cultural & Linguistic Context (Teman Tuli Note)
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.auto_awesome, size: 20, color: AppColors.primary),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Catatan Budaya Komunitas Tuli',
                                  style: AppTypography.titleMd.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Dalam percakapan BISINDO, ekspresi wajah (non-manual marker) memiliki bobot gramatikal setara dengan ketepatan posisi jari.',
                                  style: AppTypography.bodyMd.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 4. Step-by-Step Movement Breakdown
                    Text(
                      'Langkah Gerakan BISINDO',
                      style: AppTypography.titleMd.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ..._buildMovementSteps(widget.sign),
                    const SizedBox(height: AppSpacing.md),

                    // 5. Contextual Sentence Examples — contoh kalimat
                    // dari database untuk isyarat ini (contoh_kalimat).
                    // Kalau belum ada, bagian ini tidak ditampilkan.
                    if ((widget.sign.contohKalimat ?? '').isNotEmpty)
                      Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Contoh Kalimat BISINDO',
                                style: AppTypography.titleMd.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const Icon(Icons.forum_outlined, color: AppColors.primary, size: 20),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '“${widget.sign.contohKalimat}”',
                                  style: AppTypography.titleMd.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
              ),
            ),

            // Sticky Bottom Action Bar — hanya tampil kalau ada aksi
            // kamera latihan yang nyata. Sebelumnya tombol ini hanya
            // menampilkan toast, padahal modulnya tidak dibuka.
            if (widget.onOpenPracticeCamera != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: PrimaryButton(
                        label: 'Latih di Kamera AI',
                        icon: Icons.videocam,
                        onPressed: widget.onOpenPracticeCamera,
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

  Widget _buildPillTag(String label, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.labelSm.copyWith(
              color: AppColors.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// Foto isyarat: 'assets/...' dari seed Supabase dibuka sebagai aset
  /// lokal, URL http(s) dibuka dari jaringan. Kalau belum ada foto, tampil
  /// placeholder netral — bukan foto isyarat lain.
  Widget _buildSignMedia(Sign sign) {
    if (_videoReady && _videoController != null) {
      // Contain dengan rasio asli video (4/3): seluruh frame terlihat
      // supaya wajah penanda tidak terpotong di tepi player.
      return Center(
        child: AspectRatio(
          aspectRatio: _videoController!.value.aspectRatio,
          child: VideoPlayer(_videoController!),
        ),
      );
    }
    if (sign.gambarUrl.isEmpty) return _buildMediaPlaceholder(sign);
    if (sign.gambarUrl.startsWith('assets/')) {
      return Image.asset(
        sign.gambarUrl,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) =>
            _buildMediaPlaceholder(sign),
      );
    }
    return Image.network(
      sign.gambarUrl,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) =>
          _buildMediaPlaceholder(sign),
    );
  }

  /// Langkah gerakan isyarat ini. Kalau ada langkahPanduan per isyarat,
  /// pakai itu; kalau tidak ada, pakai deskripsi gerakan isyarat itu
  /// sendiri. Jangan pernah menampilkan langkah isyarat lain (sebelumnya
  /// semua isyarat menampilkan langkah TERIMA KASIH).
  List<Widget> _buildMovementSteps(Sign sign) {
    final steps = sign.langkahPanduan;
    if (steps != null && steps.isNotEmpty) {
      final cards = <Widget>[];
      for (var n = 0; n < steps.length; n++) {
        if (n > 0) cards.add(const SizedBox(height: 8));
        cards.add(_buildMovementCard(
          step: steps[n].stepNumber,
          phase: 'Fase ${steps[n].stepNumber}: ${steps[n].title}',
          detail: steps[n].description,
          hint: 'Langkah ${steps[n].stepNumber} dari ${steps.length}',
        ));
      }
      return cards;
    }
    if (sign.deskripsiGerakan.isNotEmpty) {
      return [
        _buildMovementCard(
          step: 1,
          phase: 'Gerakan',
          detail: sign.deskripsiGerakan,
          hint: 'Deskripsi gerakan isyarat ini',
        ),
      ];
    }
    return [
      _buildMovementCard(
        step: 1,
        phase: 'Panduan belum tersedia',
        detail:
            'Panduan langkah untuk isyarat ini belum tersedia. Isi dulu deskripsi dan langkah gerakannya dari sumber yang sudah dicek guru Tuli.',
        hint: 'Belum ada panduan',
      ),
    ];
  }


  Widget _buildMovementCard({
    required int step,
    required String phase,
    required String detail,
    required String hint,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.primary,
            child: Text(
              '$step',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.onPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  phase,
                  style: AppTypography.titleMd.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                ),
                const SizedBox(height: 4),
                Text(
                  hint,
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Placeholder netral untuk media player jika gambar belum ada atau luring
  Widget _buildMediaPlaceholder(Sign sign) {
    final initial = sign.label.trim().isNotEmpty
        ? sign.label.trim().substring(0, 1).toUpperCase()
        : '?';
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryFixed,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Gambar belum tersedia',
            style: AppTypography.bodyMd.copyWith(
              color: Colors.white70,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          Text(
            sign.label,
            style: AppTypography.labelMd.copyWith(
              color: Colors.white54,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
