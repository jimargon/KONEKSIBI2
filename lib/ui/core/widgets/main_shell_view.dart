import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../data/services/study_session_tracker.dart';
import '../../features/dictionary/views/dictionary_view.dart';
import '../../features/lessons/views/lesson_list_view.dart';
import '../../features/profile/views/profile_view.dart';
import '../../features/translator/views/translator_view.dart';
import 'app_bottom_nav.dart';

/// Shell utama aplikasi setelah login berhasil.
/// Menampilkan BottomNavigationBar 4 Tab (Belajar, Penerjemah, Kamus, Profil).
class MainShellView extends StatefulWidget {
  final VoidCallback onSignOut;
  final VoidCallback onOpenPreview;

  const MainShellView({
    super.key,
    required this.onSignOut,
    required this.onOpenPreview,
  });

  @override
  State<MainShellView> createState() => _MainShellViewState();
}

class _MainShellViewState extends State<MainShellView> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    // Penghitung waktu belajar jalan selama aplikasi dipakai (bukan cuma
    // saat kuis selesai). Shell ini hanya ada kalau pengguna sudah masuk.
    context.read<StudySessionTracker>().start();
  }

  @override
  void dispose() {
    try {
      context.read<StudySessionTracker>().stop();
    } catch (_) {}
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: IndexedStack(
        index: _currentIndex,
        children: [
          // Tab 0: Belajar (Layar 3 - LessonListView)
          LessonListView(
            onOpenPractice: () {
              setState(() => _currentIndex = 1);
            },
            onOpenProfile: () {
              setState(() => _currentIndex = 3);
            },
          ),

          // Tab 1: Penerjemah Gestur Kamera Real-Time (Layar 9 - TranslatorView)
          TranslatorView(
            onOpenProfile: () {
              setState(() => _currentIndex = 3);
            },
          ),

          // Tab 2: Kamus (Layar 5 - DictionaryView)
          DictionaryView(
            onOpenGestureSearch: () {
              setState(() => _currentIndex = 1);
            },
          ),

          // Tab 3: Profil & Pengaturan (Layar 9 & 10 Stitch - ProfileView)
          ProfileView(onSignOut: widget.onSignOut),
        ],
      ),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
      ),
    );
  }
}
