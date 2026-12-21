import 'package:flutter/material.dart';
import '../../features/dictionary/views/dictionary_view.dart';
import '../../features/lessons/views/lesson_list_view.dart';
import '../../features/profile/views/profile_view.dart';
import '../../features/translator/views/translator_view.dart';
import 'app_bottom_nav.dart';

/// Shell utama aplikasi setelah login berhasil.
/// Menampilkan BottomNavigationBar 4 Tab (Belajar, Penerjemah,
/// Kamus, Profil). Halaman Penerjemah hanya di tab bawah ini,
/// tanpa shortcut dari halaman lain (Azis 21 Des 2026).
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
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: IndexedStack(
        index: _currentIndex,
        children: [
          LessonListView(
            onOpenProfile: () {
              setState(() => _currentIndex = 3);
            },
          ),
          TranslatorView(
            // Kamera hanya menyala saat tab Penerjemah aktif.
            aktif: _currentIndex == 1,
            onOpenProfile: () {
              setState(() => _currentIndex = 3);
            },
          ),
          const DictionaryView(),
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
