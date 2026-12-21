import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:isyarat/data/services/supabase_service.dart';
import 'package:isyarat/domain/models/quiz_history.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';
import 'package:isyarat/ui/core/theme/app_spacing.dart';
import 'package:isyarat/ui/core/theme/app_typography.dart';

/// Halaman semua riwayat kuis, terbaru dulu (21 Desember 2026).
class QuizHistoryView extends StatefulWidget {
  const QuizHistoryView({super.key});

  @override
  State<QuizHistoryView> createState() => _QuizHistoryViewState();
}

class _QuizHistoryViewState extends State<QuizHistoryView> {
  late final Future<List<QuizHistory>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<QuizHistory>> _load() async {
    try {
      final rows =
          await context.read<SupabaseService>().getQuizHistory();
      return rows.map(QuizHistory.fromRow).toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Riwayat Kuis',
          style: AppTypography.titleLg.copyWith(
            fontWeight: FontWeight.bold,
            color: AppColors.onSurface,
          ),
        ),
      ),
      body: FutureBuilder<List<QuizHistory>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snapshot.data ?? const <QuizHistory>[];
          if (items.isEmpty) {
            return Center(
              child: Text(
                'Belum ada riwayat kuis.',
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.margin),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) =>
                QuizHistoryTile(item: items[i]),
          );
        },
      ),
    );
  }
}

/// Satu baris riwayat: jenis, skor, waktu. Dipakai kartu Profil
/// dan halaman semua riwayat.
class QuizHistoryTile extends StatelessWidget {
  final QuizHistory item;

  const QuizHistoryTile({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.quiz_outlined,
            size: 22,
            color: AppColors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kuis ${item.jenisKuis}',
                  style: AppTypography.bodyMd.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.onSurface,
                  ),
                ),
                Text(
                  item.waktuText,
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${item.skorBenar} dari ${item.totalSoal} benar',
            style: AppTypography.labelMd.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
