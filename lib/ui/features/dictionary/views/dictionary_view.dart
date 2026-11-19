import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../domain/models/sign.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../view_models/dictionary_view_model.dart';
import 'sign_detail_view.dart';

/// Layar Kamus Isyarat (Stitch Screen ID: aa6b9fa21d1d4fcca758a8edbc5acaf1)
class DictionaryView extends StatefulWidget {
  final VoidCallback? onOpenGestureSearch;

  const DictionaryView({
    super.key,
    this.onOpenGestureSearch,
  });

  @override
  State<DictionaryView> createState() => _DictionaryViewState();
}

class _DictionaryViewState extends State<DictionaryView> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DictionaryViewModel>().fetchSigns();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<DictionaryViewModel>();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kamus Isyarat',
              style: AppTypography.titleLg.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              'Katalog Kosakata BISINDO',
              style: AppTypography.labelSm.copyWith(color: AppColors.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Filter Kosakata',
            onPressed: () {},
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.secondaryFixed,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Row(
                children: [
                  const Icon(Icons.bookmark, size: 16, color: AppColors.secondaryDeep),
                  const SizedBox(width: 4),
                  Text(
                    '${viewModel.bookmarkedIds.length}',
                    style: AppTypography.labelSm.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.onSecondaryFixed,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            RefreshIndicator(
              onRefresh: () => viewModel.fetchSigns(),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  80,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Search Field Container
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.onSurface.withValues(alpha: 0.04),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.search, color: AppColors.primary, size: 22),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  onChanged: (val) => viewModel.setSearchQuery(val),
                                  style: AppTypography.bodyMd.copyWith(color: AppColors.onSurface),
                                  decoration: InputDecoration(
                                    hintText: 'Cari kata atau arti gerakan...',
                                    hintStyle: AppTypography.bodyMd.copyWith(color: AppColors.outline),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                                  ),
                                ),
                              ),
                              if (_searchController.text.isNotEmpty)
                                IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    viewModel.setSearchQuery('');
                                  },
                                ),
                              IconButton(
                                icon: const Icon(Icons.mic_none, size: 20, color: AppColors.onSurfaceVariant),
                                tooltip: 'Pencarian Suara',
                                onPressed: () {},
                              ),
                            ],
                          ),
                          const Divider(height: 8, thickness: 0.5),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                Text(
                                  'POPULER: ',
                                  style: AppTypography.labelSm.copyWith(
                                    color: AppColors.outline,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                ...['Terima Kasih', 'Maaf', 'Halo', 'Teman', 'Tidur'].map(
                                  (word) => Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ActionChip(
                                      label: Text(word, style: AppTypography.labelSm),
                                      backgroundColor: AppColors.surfaceContainer,
                                      shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                                      onPressed: () {
                                        _searchController.text = word;
                                        viewModel.setSearchQuery(word);
                                      },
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

                    // 2. Dialect Segmented Control
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerLowest,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 2,
                                  ),
                                ],
                              ),
                              child: Text(
                                'Semua BISINDO',
                                textAlign: TextAlign.center,
                                style: AppTypography.labelSm.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'Dialek Jakarta',
                              textAlign: TextAlign.center,
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'Varian Daerah',
                              textAlign: TextAlign.center,
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 3. Category Filters Horizontal List
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: viewModel.categories.map((cat) {
                          final isSelected = viewModel.selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(cat),
                              selected: isSelected,
                              showCheckmark: false,
                              selectedColor: AppColors.primary,
                              backgroundColor: AppColors.surfaceContainerLowest,
                              labelStyle: AppTypography.labelMd.copyWith(
                                color: isSelected ? AppColors.onPrimary : AppColors.onSurface,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              ),
                              shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
                              onSelected: (_) => viewModel.setCategory(cat),
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                    const SizedBox(height: AppSpacing.sm),

                    // 4. Alphabet Scrubber Bar
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: viewModel.alphabets.map((letter) {
                            final isSelected = viewModel.selectedLetter == letter;
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: GestureDetector(
                                onTap: () => viewModel.setLetter(letter),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: isSelected ? AppColors.primary : Colors.transparent,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      letter,
                                      style: AppTypography.labelMd.copyWith(
                                        color: isSelected ? AppColors.onPrimary : AppColors.onSurfaceVariant,
                                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 5. Dictionary Sign Items List
                    if (viewModel.isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                      )
                    else if (viewModel.filteredSigns.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Text(
                            'Tidak ada isyarat yang cocok.',
                            style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                          ),
                        ),
                      )
                    else
                      ...viewModel.filteredSigns.map((sign) => _buildSignCard(context, viewModel, sign)),

                    const SizedBox(height: AppSpacing.md),

                    // 6. Offline Download Card
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.primary.withValues(alpha: 0.1),
                            AppColors.primaryFixed.withValues(alpha: 0.3),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.offline_pin, color: AppColors.onPrimary, size: 22),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Kamus Offline Siap Pakai',
                                  style: AppTypography.titleMd.copyWith(fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  'Tersimpan otomatis di penyimpanan lokal untuk akses tanpa internet.',
                                  style: AppTypography.bodyMd.copyWith(
                                    fontSize: 12,
                                    color: AppColors.onSurfaceVariant,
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
              ),
            ),

            // Floating Sticky Search by Gesture Camera Pill
            Positioned(
              bottom: 16,
              left: 20,
              right: 20,
              child: Center(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.photo_camera_front, size: 20),
                  label: const Text('Cari Lewat Kamera (Gestur ke Kata)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                    foregroundColor: AppColors.onSecondary,
                    elevation: 6,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
                  ),
                  onPressed: widget.onOpenGestureSearch,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignCard(BuildContext context, DictionaryViewModel vm, Sign sign) {
    final isFav = vm.isBookmarked(sign.id);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.onSurface.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Image Thumbnail
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 72,
                      height: 72,
                      color: AppColors.surfaceContainer,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (sign.gambarUrl.isNotEmpty)
                            Image.network(
                              sign.gambarUrl,
                              fit: BoxFit.cover,
                              width: 72,
                              height: 72,
                              errorBuilder: (context, error, stackTrace) =>
                                  _buildThumbnailPlaceholder(sign),
                            )
                          else
                            _buildThumbnailPlaceholder(sign),
                          Positioned(
                            bottom: 4,
                            right: 4,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.play_circle, size: 14, color: AppColors.primary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                sign.label,
                                style: AppTypography.titleLg.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.onSurface,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                isFav ? Icons.star : Icons.star_border,
                                color: isFav ? AppColors.secondary : AppColors.outline,
                                size: 22,
                              ),
                              onPressed: () => vm.toggleBookmark(sign.id),
                            ),
                          ],
                        ),
                        Text(
                          sign.deskripsiGerakan,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          children: [
                            _buildMiniChip('BISINDO'),
                            _buildMiniChip(sign.kategori ?? 'Umum'),
                            _buildMiniChip('Pemula', color: AppColors.primaryFixed),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
              decoration: const BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // ASSUMPTION: T-16 'Video 3D' dan 'Deteksi AI' adalah badge kemampuan fitur (read-only), bukan tombol interaktif
                  Row(
                    children: [
                      _buildCapabilityBadge(
                        icon: Icons.videocam_outlined,
                        label: 'Video 3D',
                        color: AppColors.primary,
                        tooltip: 'Pratinjau visual gerak 3D di halaman Detail',
                      ),
                      const SizedBox(width: 6),
                      _buildCapabilityBadge(
                        icon: Icons.auto_awesome,
                        label: 'Deteksi AI',
                        color: AppColors.secondary,
                        tooltip: 'Mendukung validasi kamera MediaPipe AI',
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.volume_up, size: 18, color: AppColors.onSurfaceVariant),
                        tooltip: 'Putar Suara',
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Audio: ${sign.label}'), duration: const Duration(seconds: 1)),
                          );
                        },
                      ),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.play_arrow, size: 16),
                        label: const Text('Detail'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.onPrimary,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
                        ),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => SignDetailView(sign: sign),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Placeholder netral untuk kartu isyarat jika gambar belum ada atau jaringan luring
  Widget _buildThumbnailPlaceholder(Sign sign) {
    final initial = sign.label.trim().isNotEmpty
        ? sign.label.trim().substring(0, 1).toUpperCase()
        : '?';
    return Container(
      width: 72,
      height: 72,
      color: AppColors.surfaceContainerHigh,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: AppTypography.titleMd.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'BISINDO',
            style: AppTypography.labelSm.copyWith(
              fontSize: 9,
              color: AppColors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// Lencana kemampuan fitur informatif (non-button badge)
  Widget _buildCapabilityBadge({
    required IconData icon,
    required String label,
    required Color color,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: color.withValues(alpha: 0.25),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTypography.labelSm.copyWith(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniChip(String text, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color ?? AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        text,
        style: AppTypography.labelSm.copyWith(
          color: AppColors.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
