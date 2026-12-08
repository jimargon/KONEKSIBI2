import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../data/models/quiz_result_dto.dart';
import '../../../data/services/local_storage_service.dart';
import '../../../data/services/supabase_service.dart';
import '../../features/lessons/views/lesson_list_view.dart';
import '../../features/quiz/views/quiz_view.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Membuka bottom sheet notifikasi interaktif.
void showNotificationsModal(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: AppRadius.bottomSheetRadius,
    ),
    builder: (ctx) => const NotificationBottomSheet(),
  );
}

class NotificationBottomSheet extends StatefulWidget {
  const NotificationBottomSheet({super.key});

  @override
  State<NotificationBottomSheet> createState() => _NotificationBottomSheetState();
}

class _NotificationBottomSheetState extends State<NotificationBottomSheet> {
  List<_NotificationItem> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  /// Notifikasi dibaca dari tabel notifications di Supabase (hanya yang
  /// aktif). Isinya template "pertama kali" — tidak ada lagi
  /// 'Modul Bab 4 Tersedia' (modul itu tidak ada) dan tidak ada lagi
  /// notifikasi streak / tantangan kuis palsu dengan bonus +20 XP.
  /// Selain 4 template pertama, ada template per lencana (Pelajar Abjad,
  /// Pelajar Angka, Penyapa Ramah, dst.) — masing-masing hanya tampil
  /// kalau lencananya sudah didapat — dan template berbasis hitungan
  /// ("Modul Kedua Selesai", "Semua Modul Selesai", "Kuis Harian
  /// Selesai", "Kuis ke-10 Selesai") untuk capaian kedua dan seterusnya.
  /// Kalau database kosong atau offline, tampilkan keadaan kosong.
  Future<void> _loadNotifications() async {
    List<Map<String, dynamic>> rows = [];
    try {
      final supabase = Provider.of<SupabaseService>(context, listen: false);
      rows = await supabase.getNotifications();
    } catch (_) {}

    // Notifikasi "pertama kali" hanya muncul kalau aksinya sudah
    // benar-benar dilakukan pengguna. Kalau belum, jangan tampilkan:
    // "Kuis Pertama Selesai" hanya setelah kuis pertama selesai,
    // "Modul Pertama Selesai" hanya setelah satu modul benar-benar
    // selesai, "Kuis Sempurna!" hanya setelah 5/5.
    bool hasFinishedQuiz = false;
    bool hasPerfectQuiz = false;
    bool hasFinishedModule = false;
    // Capaian berulang (ronde 7): sebelumnya tidak ada template untuk
    // penyelesaian kuis/modul kedua dan seterusnya, jadi menyelesaikan
    // kuis Angka dan kuis harian tidak menambah notifikasi apa pun.
    // Hitungan di bawah dipakai kondisi shouldShow untuk template
    // berbasis hitungan ("Modul Kedua Selesai", "Semua Modul Selesai",
    // "Kuis Harian Selesai", "Kuis ke-10 Selesai").
    int finishedModuleCount = 0;
    int quizCount = 0;
    bool hasDailyQuiz = false;
    // Daftar hasil kuis dipakai juga untuk item notifikasi per
    // penyelesaian kuis (ronde 8), jadi disimpan di luar try.
    List<QuizResultDto> results = [];
    try {
      final supabase = Provider.of<SupabaseService>(context, listen: false);
      results = await supabase.getQuizResults();
      hasFinishedQuiz = results.isNotEmpty;
      quizCount = results.length;
      // Kuis harian dikenali dari quiz_id (bukan lessonId): hasil
      // kuis harian tersimpan dengan lesson_id UUID baris lesson
      // "Kuis Harian" dan quiz_id 'daily_quiz_1'. Cek lessonId juga
      // dipertahankan untuk baris lama (kalau ada).
      hasDailyQuiz = results.any(
        (r) => r.quizId == 'daily_quiz_1' || r.lessonId == 'daily_quiz_1',
      );
      hasPerfectQuiz = results.any(
        (r) => r.totalSoal > 0 && r.skor >= r.totalSoal,
      );
      final progress = await supabase.getUserProgress();
      hasFinishedModule =
          progress.values.any((row) => row['selesai'] == true);
      finishedModuleCount =
          progress.values.where((row) => row['selesai'] == true).length;
    } catch (_) {}

    // Lencana yang sudah didapat pengguna — template notifikasi per lencana
    // (mis. 'Pelajar Angka', 'Penyapa Ramah') hanya tampil kalau lencananya
    // sudah didapat, sekali untuk tiap prestasi. Sebelumnya lembar ini
    // cuma kenal 4 template pertama, jadi lencana/modul berikutnya tidak
    // pernah memunculkan notifikasi.
    var ownedBadges = <String>{};
    try {
      final supabase = Provider.of<SupabaseService>(context, listen: false);
      ownedBadges = (await supabase.getUserBadgeNames()).toSet();
    } catch (_) {}

    bool shouldShow(String title) {
      final t = title.trim().toLowerCase();
      if (t.contains('kuis sempurna')) return hasPerfectQuiz;
      if (t.contains('kuis pertama')) return hasFinishedQuiz;
      if (t.contains('modul pertama')) return hasFinishedModule;
      if (t.contains('selamat datang')) return true;
      // Template berbasis hitungan (ronde 7): tampil sekali tiap
      // capaian tercapai, tanpa duplikat (judul unik + dedup di bawah).
      if (t.contains('modul kedua selesai')) return finishedModuleCount >= 2;
      if (t.contains('semua modul selesai')) return finishedModuleCount >= 3;
      if (t.contains('kuis harian selesai')) return hasDailyQuiz;
      if (t.contains('kuis ke-10 selesai')) return quizCount >= 10;
      // Template lencana (judulnya sama dengan nama lencana): tampil hanya
      // kalau lencananya sudah didapat.
      return ownedBadges.any((b) => b.trim().toLowerCase() == t);
    }

    Set<String> readIds = {};
    try {
      final storage = Provider.of<LocalStorageService>(context, listen: false);
      readIds = storage.getReadNotificationIds();
    } catch (_) {}

    // Satu notifikasi untuk TIAP penyelesaian kuis (ronde 8).
    // Sebelumnya menyelesaikan kuis tidak menambah notifikasi apa pun
    // kalau semua template "pertama kali" + per lencana + berbasis
    // hitungan sudah pernah tampil — tidak ada peristiwa "kuis
    // selesai" untuk kuis kedua dan seterusnya. Sekarang tiap baris
    // quiz_results jadi satu item dengan id stabil 'quiz_<id>': satu
    // penyelesaian = satu notifikasi, tanpa duplikat saat reload
    // (barisnya cuma satu di database) dan tanpa duplikat saat lembar
    // dibuka berkali-kali. Status dibaca tersimpan per id di
    // LocalStorage, sama seperti template. Item terbaru tampil paling
    // atas (getQuizResults sudah urut terbaru dulu).
    final lessonKategoriById = <String, String>{};
    try {
      final supabase = Provider.of<SupabaseService>(context, listen: false);
      final lessons = await supabase.getLessons();
      for (final l in lessons) {
        lessonKategoriById[l.id.toString()] = l.kategori;
      }
    } catch (_) {}
    final quizItems = <_NotificationItem>[];
    {
      final seenQuizIds = <String>{};
      for (final r in results) {
        final itemId = 'quiz_${r.id}';
        if (!seenQuizIds.add(itemId)) continue;
        final isDaily = r.quizId == 'daily_quiz_1' ||
            r.lessonId == 'daily_quiz_1';
        final kategori = lessonKategoriById[r.lessonId];
        final label = isDaily
            ? 'Kuis Harian'
            : (kategori == null || kategori.isEmpty
                ? 'Kuis Modul'
                : 'Kuis Modul $kategori');
        quizItems.add(_NotificationItem(
          id: itemId,
          title: 'Kuis Selesai',
          message:
              '$label \u2014 ${r.skor}/${r.totalSoal} benar \u2022 ${_formatShortDateTime(r.waktu)}',
          time: '',
          icon: Icons.quiz_outlined,
          iconColor: AppColors.primary,
          isUnread: !readIds.contains(itemId),
          lessonId: r.lessonId,
          quizId: r.quizId ?? '',
        ));
      }
    }

    if (!mounted) return;
    setState(() {
      final seenTitles = <String>{};
      final templateItems = rows.where((row) {
        final title = row['judul']?.toString() ?? '';
        if (!shouldShow(title)) return false;
        return seenTitles.add(title.trim().toLowerCase());
      }).map((row) {
        final id = row['id']?.toString() ?? '';
        return _NotificationItem(
          id: id,
          title: row['judul']?.toString() ?? '',
          message: row['isi']?.toString() ?? '',
          time: '',
          icon: _iconForTitle(row['judul']?.toString() ?? ''),
          iconColor: AppColors.primary,
          isUnread: !readIds.contains(id),
        );
      }).toList();
      // Item per kuis di atas (terbaru dulu), lalu template.
      _notifications = [...quizItems, ...templateItems];
      _isLoading = false;
    });
  }

  IconData _iconForTitle(String title) {
    final t = title.toLowerCase();
    if (t.contains('kuis')) return Icons.quiz_outlined;
    if (t.contains('modul')) return Icons.menu_book;
    if (t.contains('pelajar') ||
        t.contains('penyapa') ||
        t.contains('langkah') ||
        t.contains('bookmark') ||
        t.contains('penerjemah') ||
        t.contains('streak')) {
      return Icons.emoji_events_outlined;
    }
    return Icons.notifications_active;
  }

  /// Ketuk baris notifikasi: tandai dibaca (tersimpan) lalu buka
  /// hal yang dituju — kuis untuk notifikasi kuis, daftar Belajar
  /// untuk notifikasi modul / selamat datang.
  Future<void> _openNotification(_NotificationItem item) async {
    try {
      final storage = Provider.of<LocalStorageService>(context, listen: false);
      await storage.markNotificationRead(item.id);
    } catch (_) {}
    if (!mounted) return;
    setState(() => item.isUnread = false);
    Navigator.of(context).pop();
    // Item per penyelesaian kuis (ronde 8) membawa lessonId-nya:
    // kuis harian dibuka ke kuis harian, kuis modul dibuka ke daftar
    // Belajar (bukan ke kuis harian seperti template 'Kuis ...').
    if (item.quizId == 'daily_quiz_1' || item.lessonId == 'daily_quiz_1') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const QuizView(
            chapterTitle: 'Tantangan Harian',
            lessonId: 'daily_quiz_1',
          ),
        ),
      );
      return;
    }
    if (item.lessonId.isNotEmpty) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const LessonListView()),
      );
      return;
    }
    final title = item.title.toLowerCase();
    if (title.contains('kuis')) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const QuizView(
            chapterTitle: 'Tantangan Harian',
            lessonId: 'daily_quiz_1',
          ),
        ),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const LessonListView()),
      );
    }
  }

  Future<void> _markAllAsRead() async {
    try {
      final storage = Provider.of<LocalStorageService>(context, listen: false);
      await storage.markAllNotificationsRead(
        _notifications.map((n) => n.id),
      );
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      for (var item in _notifications) {
        item.isUnread = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.margin,
          vertical: AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.notifications_active, color: AppColors.primary, size: 24),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'Pemberitahuan',
                      style: AppTypography.titleLg.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (_notifications.isNotEmpty)
                  TextButton(
                    onPressed: _markAllAsRead,
                    child: Text(
                      'Tandai Dibaca',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const Divider(height: 16),

            // Notification List or Empty State
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_notifications.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: const BoxDecoration(
                          color: AppColors.surfaceContainerHigh,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.notifications_off_outlined,
                          size: 32,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Belum ada notifikasi',
                        style: AppTypography.titleMd.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.onSurface,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Pemberitahuan aktivitas dan pengingat belajar akan muncul di sini.',
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _notifications.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = _notifications[index];
                    return InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      onTap: () => _openNotification(item),
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: item.isUnread
                              ? AppColors.primaryContainer.withValues(alpha: 0.3)
                              : AppColors.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: item.isUnread
                              ? Border.all(color: AppColors.primary.withValues(alpha: 0.25))
                              : Border.all(color: AppColors.outlineVariant.withValues(alpha: 0.5)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: item.iconColor.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(item.icon, color: item.iconColor, size: 20),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    style: AppTypography.labelLg.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item.message,
                                    style: AppTypography.bodyMd.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (item.isUnread)
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(top: 6, left: 4),
                                decoration: const BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Format tanggal pendek Indonesia, mis. '7 Des 2026'.
String _formatShortDate(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

/// Format tanggal + jam pendek Indonesia, mis. '7 Des 2026 • 15:58'.
/// Dipakai pesan notifikasi per penyelesaian kuis: dua penyelesaian
/// modul yang sama dengan skor sama di hari yang sama sebelumnya
/// tampil identik (pesan hanya memakai tanggal) dan terlihat seperti
/// duplikat — dengan jamnya, keduanya bisa dibedakan.
String _formatShortDateTime(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '${_formatShortDate(iso)} • $hh:$mm';
}

class _NotificationItem {
  final String id;
  final String title;
  final String message;
  final String time;
  final IconData icon;
  final Color iconColor;
  bool isUnread;
  // Id pelajaran untuk item per penyelesaian kuis (ronde 8): dipakai
  // _openNotification untuk membuka tempat yang tepat. Kosong untuk
  // item template (navigasi ikut judul seperti sebelumnya).
  final String lessonId;
  // Id kuis (kolom quiz_id, mis. 'daily_quiz_1'): dipakai untuk
  // mengenali item kuis harian — lessonId hasil kuis harian adalah
  // UUID baris lesson "Kuis Harian", bukan 'daily_quiz_1'.
  final String quizId;

  _NotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.time,
    required this.icon,
    required this.iconColor,
    required this.isUnread,
    this.lessonId = '',
    this.quizId = '',
  });
}
