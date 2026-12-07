import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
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
  bool _showOnlyBookmarked = false;
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  bool _speechInitialized = false;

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
    if (_isListening) {
      _speech.stop();
    }
    super.dispose();
  }

  Future<void> _toggleListening(DictionaryViewModel viewModel) async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) {
        setState(() {
          _isListening = false;
        });
      }
      return;
    }

    try {
      final status = await Permission.microphone.status;
      if (status.isPermanentlyDenied) {
        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Izin mikrofon dinonaktifkan permanen. Harap aktifkan di Pengaturan.'),
              duration: Duration(seconds: 3),
            ),
          );
        }
        return;
      }

      if (!status.isGranted) {
        final requestStatus = await Permission.microphone.request();
        if (!requestStatus.isGranted) {
          if (mounted) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Izin mikrofon diperlukan untuk melakukan pencarian suara.'),
                duration: Duration(seconds: 2),
              ),
            );
          }
          return;
        }
      }

      if (!_speechInitialized) {
        _speechInitialized = await _speech.initialize(
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              if (mounted) {
                setState(() {
                  _isListening = false;
                });
              }
            }
          },
          onError: (errorNotification) {
            if (mounted) {
              setState(() {
                _isListening = false;
              });
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Pengenalan suara: ${errorNotification.errorMsg}'),
                  duration: const Duration(seconds: 2),
                ),
              );
            }
          },
        );
      }

      if (!_speechInitialized) {
        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Fitur pengenalan suara tidak tersedia pada perangkat ini.'),
              duration: Duration(seconds: 2),
            ),
          );
        }
        return;
      }

      setState(() {
        _isListening = true;
      });

      await _speech.listen(
        onResult: (result) {
          if (mounted) {
            setState(() {
              _searchController.text = result.recognizedWords;
            });
            viewModel.setSearchQuery(result.recognizedWords);
            if (result.finalResult) {
              setState(() {
                _isListening = false;
              });
            }
          }
        },
        listenOptions: stt.SpeechListenOptions(
          localeId: 'id_ID',
          listenMode: stt.ListenMode.search,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _isListening = false;
        });
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memulai mikrofon: $e'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _showDeleteConfirmDialog(BuildContext context, DictionaryViewModel vm, Sign sign) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus dari Simpanan?'),
        content: Text('Apakah Anda yakin ingin menghapus "${sign.label}" dari kamus tersimpan?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await vm.deleteSavedSign(sign.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"${sign.label}" dihapus dari simpanan.'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _showEditNoteDialog(BuildContext context, DictionaryViewModel vm, Sign sign) async {
    final controller = TextEditingController(text: vm.getNote(sign.id));
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Catatan: ${sign.label}'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Tulis catatan pribadi untuk isyarat ini...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              await vm.updateNote(sign.id, controller.text.trim());
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Catatan tersimpan.'),
                    duration: Duration(seconds: 2),
                  ),
                );
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  void _showFilterModal(BuildContext context, DictionaryViewModel viewModel) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) {
        return ChangeNotifierProvider<DictionaryViewModel>.value(
          value: viewModel,
          child: Consumer<DictionaryViewModel>(
            builder: (context, vm, _) {
              return Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
                ),
                padding: EdgeInsets.only(
                  top: AppSpacing.md,
                  left: AppSpacing.md,
                  right: AppSpacing.md,
                  bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Filter Kosakata',
                          style: AppTypography.titleMd.copyWith(fontWeight: FontWeight.bold),
                        ),
                        TextButton(
                          onPressed: () {
                            vm.setCategory('Semua');
                          },
                          child: const Text('Reset'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Kategori',
                      style: AppTypography.labelMd.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: vm.categories.map((cat) {
                        final isSelected = vm.selectedCategory == cat && vm.selectedLetter == null;
                        return FilterChip(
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
                          onSelected: (_) {
                            vm.setCategory(cat);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Huruf Awal',
                      style: AppTypography.labelMd.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: vm.alphabets.map((letter) {
                          final isSelected = vm.selectedLetter == letter;
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: ChoiceChip(
                              label: Text(letter),
                              selected: isSelected,
                              selectedColor: AppColors.primary,
                              backgroundColor: AppColors.surfaceContainerLowest,
                              labelStyle: AppTypography.labelSm.copyWith(
                                color: isSelected ? AppColors.onPrimary : AppColors.onSurface,
                                fontWeight: FontWeight.bold,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              onSelected: (_) {
                                vm.setLetter(letter);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.onPrimary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => Navigator.pop(bottomSheetContext),
                      child: const Text('Terapkan Filter'),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<DictionaryViewModel>();
    final displayedSigns = _showOnlyBookmarked
        ? viewModel.filteredSigns.where((s) => viewModel.bookmarkedIds.contains(s.id)).toList()
        : viewModel.filteredSigns;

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
            onPressed: () => _showFilterModal(context, viewModel),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Tooltip(
              message: _showOnlyBookmarked
                  ? 'Tampilkan Semua Kosakata'
                  : 'Tampilkan Kosakata Tersimpan',
              child: InkWell(
                onTap: () {
                  if (viewModel.bookmarkedIds.isEmpty && !_showOnlyBookmarked) {
                    ScaffoldMessenger.of(context).hideCurrentSnackBar();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Belum ada kosakata yang disimpan.'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                    return;
                  }
                  setState(() {
                    _showOnlyBookmarked = !_showOnlyBookmarked;
                  });
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        _showOnlyBookmarked
                            ? 'Menampilkan kosakata tersimpan'
                            : 'Menampilkan semua kosakata',
                      ),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _showOnlyBookmarked
                        ? AppColors.secondary
                        : AppColors.secondaryFixed,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bookmark,
                        size: 16,
                        color: _showOnlyBookmarked
                            ? AppColors.onSecondary
                            : AppColors.secondaryDeep,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${viewModel.bookmarkedIds.length}',
                        style: AppTypography.labelSm.copyWith(
                          fontWeight: FontWeight.bold,
                          color: _showOnlyBookmarked
                              ? AppColors.onSecondary
                              : AppColors.onSecondaryFixed,
                        ),
                      ),
                    ],
                  ),
                ),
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
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: AppSpacing.sm),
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
                              const Padding(
                                padding: EdgeInsets.only(left: 2),
                                child: Icon(Icons.search, color: AppColors.primary, size: 22),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  onChanged: (val) => viewModel.setSearchQuery(val),
                                  style: AppTypography.bodyMd.copyWith(color: AppColors.onSurface),
                                  decoration: InputDecoration(
                                    hintText: _isListening
                                        ? 'Mendengarkan suara...'
                                        : 'Cari kata atau arti gerakan...',
                                    hintStyle: AppTypography.bodyMd.copyWith(
                                      color: _isListening ? AppColors.primary : AppColors.outline,
                                      fontStyle: _isListening ? FontStyle.italic : FontStyle.normal,
                                    ),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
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
                                icon: Icon(
                                  _isListening ? Icons.mic : Icons.mic_none,
                                  size: 20,
                                  color: _isListening ? AppColors.primary : AppColors.onSurfaceVariant,
                                ),
                                tooltip: _isListening ? 'Berhenti Mendengarkan' : 'Pencarian Suara',
                                onPressed: () => _toggleListening(viewModel),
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
                        children: viewModel.dialects.map((dialect) {
                          final isSelected = viewModel.selectedDialect == dialect;
                          return Expanded(
                            child: InkWell(
                              onTap: () => viewModel.setDialect(dialect),
                              borderRadius: BorderRadius.circular(8),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.surfaceContainerLowest
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: isSelected
                                      ? [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.05),
                                            blurRadius: 2,
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Text(
                                  dialect,
                                  textAlign: TextAlign.center,
                                  style: AppTypography.labelSm.copyWith(
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.onSurfaceVariant,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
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
                    else if (displayedSigns.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Text(
                            _showOnlyBookmarked
                                ? 'Tidak ada kosakata tersimpan yang cocok.'
                                : 'Tidak ada isyarat yang cocok.',
                            style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                          ),
                        ),
                      )
                    else
                      ...displayedSigns.map((sign) => _buildSignCard(context, viewModel, sign)),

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

                    // Tombol masuk ke ALUR gulir daftar (bukan lagi
                    // Positioned melayang): sebelumnya tombol oranye
                    // menutupi entri "1", "B", "D", "K" dan banner saat
                    // daftar digeser, karena hanya entri terakhir yang
                    // dilindungi jarak bawah.
                    const SizedBox(height: 8),
                    Center(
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
                    const SizedBox(height: 16),
                  ],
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
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isFav)
                                  IconButton(
                                    icon: const Icon(Icons.edit_note, size: 22, color: AppColors.primary),
                                    tooltip: 'Ubah Catatan',
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                    onPressed: () => _showEditNoteDialog(context, vm, sign),
                                  ),
                                IconButton(
                                  icon: Icon(
                                    isFav ? Icons.star : Icons.star_border,
                                    color: isFav ? AppColors.secondary : AppColors.outline,
                                    size: 22,
                                  ),
                                  tooltip: isFav ? 'Hapus Simpanan' : 'Simpan Kosakata',
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                  onPressed: () async {
                                    if (isFav) {
                                      _showDeleteConfirmDialog(context, vm, sign);
                                    } else {
                                      // Tunggu hasil simpan dulu, baru tampilkan toast
                                      // sesuai hasil sebenarnya — sebelumnya toast
                                      // "disimpan" langsung tampil tanpa await,
                                      // padahal penyimpanannya bisa gagal (throw
                                      // SQLite di Web). Toast kedua juga berbohong
                                      // karena saveSign adalah toggle (ketukan
                                      // kedua menghapus, tapi toast bilang
                                      // "disimpan").
                                      final saved = await vm.saveSign(sign.id);
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(saved
                                              ? '"${sign.label}" disimpan ke kamus.'
                                              : 'Gagal menyimpan "${sign.label}". Coba lagi.'),
                                          duration: const Duration(seconds: 2),
                                        ),
                                      );
                                    }
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (vm.getNote(sign.id).isNotEmpty) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.outlineVariant.withValues(alpha: 0.5)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.sticky_note_2_outlined, size: 14, color: AppColors.primary),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    vm.getNote(sign.id),
                                    style: AppTypography.labelSm.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                      fontStyle: FontStyle.italic,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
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
                  // Badge jujur sesuai data di database: 'Video' hanya
                  // kalau isyarat ini punya video_url, 'Gambar' hanya
                  // kalau punya gambar_url. Tidak ada lagi klaim
                  // 'Video 3D' dan 'Deteksi AI' yang belum terbukti.
                  Flexible(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if ((sign.videoUrl ?? '').isNotEmpty) ...[
                            _buildCapabilityBadge(
                              icon: Icons.videocam_outlined,
                              label: 'Video',
                              color: AppColors.primary,
                              tooltip: 'Video isyarat tersedia di halaman Detail',
                            ),
                            const SizedBox(width: 4),
                          ],
                          if (sign.gambarUrl.isNotEmpty)
                            _buildCapabilityBadge(
                              icon: Icons.image_outlined,
                              label: 'Gambar',
                              color: AppColors.secondary,
                              tooltip: 'Gambar isyarat tersedia di halaman Detail',
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.volume_up, size: 18, color: AppColors.onSurfaceVariant),
                        tooltip: 'Putar Suara',
                        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                        padding: const EdgeInsets.all(4),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Audio: ${sign.label}'), duration: const Duration(seconds: 1)),
                          );
                        },
                      ),
                      const SizedBox(width: 2),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.play_arrow, size: 15),
                        label: const Text('Detail'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.onPrimary,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
