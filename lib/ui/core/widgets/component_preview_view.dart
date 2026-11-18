import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_bottom_nav.dart';
import 'brand_header_pill.dart';
import 'primary_button.dart';
import 'secondary_button.dart';
import 'status_chip.dart';

/// Halaman pratinjau komponen desain (Fase 1: Verifikasi Design Tokens Stitch)
class ComponentPreviewView extends StatefulWidget {
  final ValueChanged<ThemeMode>? onToggleTheme;
  final ThemeMode currentThemeMode;

  const ComponentPreviewView({
    super.key,
    this.onToggleTheme,
    this.currentThemeMode = ThemeMode.light,
  });

  @override
  State<ComponentPreviewView> createState() => _ComponentPreviewViewState();
}

class _ComponentPreviewViewState extends State<ComponentPreviewView> {
  int _navIndex = 0;
  int _selectedChipIndex = 0;
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const BrandHeaderPill(),
        actions: [
          IconButton(
            tooltip: isDark ? 'Beralih ke Tema Terang' : 'Beralih ke Tema Gelap',
            icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
            onPressed: () {
              widget.onToggleTheme?.call(
                isDark ? ThemeMode.light : ThemeMode.dark,
              );
            },
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _navIndex,
        onDestinationSelected: (index) {
          setState(() => _navIndex = index);
        },
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: [
          // Header info
          Text(
            'Pratinjau Desain Token Stitch',
            style: AppTypography.headlineMd,
          ),
          const SizedBox(height: 4),
          Text(
            'Verifikasi palet warna, tipografi, radius sudut, dan komponen bersama.',
            style: AppTypography.bodyMd,
          ),
          const SizedBox(height: AppSpacing.lg),

          // Section 1: Badges & Chips
          _buildSectionHeader('1. Badges & Status Chips'),
          const SizedBox(height: AppSpacing.sm),
          const OfflinePrivacyBadge(),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: const [
              OverlayBadgeChip(label: '100% BISINDO Alami', dotColor: AppColors.secondaryContainer),
              OverlayBadgeChip(label: 'Deteksi Cepat AI', dotColor: AppColors.primary),
              OverlayBadgeChip(label: 'Ruang Ramah Inklusi', dotColor: AppColors.secondary),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              AppFilterChip(
                label: 'Semua Kategori',
                isSelected: _selectedChipIndex == 0,
                onTap: () => setState(() => _selectedChipIndex = 0),
              ),
              AppFilterChip(
                label: 'Abjad A-Z',
                isSelected: _selectedChipIndex == 1,
                onTap: () => setState(() => _selectedChipIndex = 1),
              ),
              AppFilterChip(
                label: 'Angka',
                isSelected: _selectedChipIndex == 2,
                onTap: () => setState(() => _selectedChipIndex = 2),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Section 2: Buttons
          _buildSectionHeader('2. Tombol (Buttons)'),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'Mulai Belajar (Primary)',
            icon: Icons.arrow_forward_rounded,
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Tombol Utama Ditekan!')),
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'Memuat...',
            isLoading: _isLoading,
            onPressed: () {
              setState(() => _isLoading = true);
              Future.delayed(const Duration(seconds: 2), () {
                if (mounted) setState(() => _isLoading = false);
              });
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          SecondaryButton(
            label: 'Lihat Kamus Isyarat (Secondary)',
            icon: Icons.menu_book_rounded,
            onPressed: () {},
          ),
          const SizedBox(height: AppSpacing.lg),

          // Section 3: Cards & Elevation
          _buildSectionHeader('3. Kartu Materi / Gestur (Cards)'),
          const SizedBox(height: AppSpacing.sm),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.cardPadding),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    child: const Icon(
                      Icons.sign_language_rounded,
                      color: AppColors.primary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Abjad BISINDO A-Z', style: AppTypography.titleMd),
                        const SizedBox(height: 2),
                        Text('26 Gestur Tangan • Pemula', style: AppTypography.bodyMd),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: AppColors.outline),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Section 4: Color Swatches
          _buildSectionHeader('4. Palet Warna (Color Swatches)'),
          const SizedBox(height: AppSpacing.sm),
          _buildColorRow('Primary (#0F9D94)', AppColors.primary, AppColors.onPrimary),
          _buildColorRow('Secondary Accent (#FF8A3D)', AppColors.secondary, AppColors.onSecondary),
          _buildColorRow('Primary Container (#E6F5F4)', AppColors.primaryContainer, AppColors.primaryDark),
          _buildColorRow('Neutral Dark (#091E25)', AppColors.onSurface, Colors.white),
          _buildColorRow('Detection Accent (#00F2DE)', AppColors.detectionOverlayAccent, Colors.black),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: AppTypography.titleLg.copyWith(
        color: AppColors.primaryDark,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _buildColorRow(String name, Color bg, Color text) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Text(
        name,
        style: AppTypography.labelMd.copyWith(color: text, fontWeight: FontWeight.bold),
      ),
    );
  }
}

