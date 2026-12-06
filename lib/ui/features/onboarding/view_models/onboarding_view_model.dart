import 'package:flutter/material.dart';
import '../../../../data/repositories/auth_repository.dart';

class OnboardingSlideData {
  final String title;
  final String description;
  final String badgeText;
  final String imageUrl;

  const OnboardingSlideData({
    required this.title,
    required this.description,
    required this.badgeText,
    required this.imageUrl,
  });
}

class OnboardingViewModel extends ChangeNotifier {
  final AuthRepository authRepository;

  OnboardingViewModel({required this.authRepository});

  int _currentSlide = 0;
  int get currentSlide => _currentSlide;
  static const int totalSlides = 3;

  bool get isLastSlide => _currentSlide == totalSlides - 1;

  final List<OnboardingSlideData> slides = const [
    OnboardingSlideData(
      title: 'Belajar Bahasa Isyarat Lebih Mudah & Mandiri',
      description:
          'Kenali abjad, angka, dan percakapan sehari-hari lewat pelajaran, Kamus, dan kuis interaktif.',
      badgeText: '100% BISINDO Alami',
      imageUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuBdmLPorRF4zW4s3XxcaPrCFC_H41D7RnREChtbBakGLJlHAXXHfbXvpKpCtBjgMuDvGZ1O1tcoSrH4qYmjnoS1H9H6VqLw5GsoCiReMq5Y6PST6oEOYXP2EWTAiV93hzzlGBTNjemQRyNV41xSdYAkgwirnSQ_v-JKj-Gu5Q3GYFeXHD7dNk-X0mOfsfbMgapynA-xXWiB-FYMOtjczem3gld0p7iAWZSK_5ePihEE',
    ),
    OnboardingSlideData(
      // Jujur: deteksi kamera real-time belum berjalan (belum ada model
      // terpasang), jadi slide ini tidak lagi menjanjikan "koreksi
      // seketika" dan "terjemahan instan".
      title: 'Latihan Posisi Tangan dengan Kamera',
      description:
          'Arahkan kamera ke gerakan tangan Anda untuk berlatih posisi tangan dengan panduan di layar. Video tidak disimpan atau dikirim ke mana pun.',
      badgeText: 'Latihan Kamera',
      imageUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuB2NW4DwXUyaN6fQYriiyUN1Zf7Bhi4-6Cmm-qwdNJVDv5qrnX5zY1YUfOeN9F_ojDOdWpabmSyCIPbXNinVeK8OChq8dhffREYKrBRdzkfdENVaraUp7K7xxs5D-7n-pN-fcisqMkuijOHz_2xTkJGKp7o_1UBLu9gAYHbYkBb00cfaI7XFo34nf5VRqPaH8RzafgiBzUI91DMJdJjfGBffwAnmy0kgevGSUOkop7k',
    ),
    OnboardingSlideData(
      title: 'Jembatani Obrolan Teman Tuli & Teman Dengar',
      description:
          'Bangun komunikasi tanpa sekat. Mulai langkah pertama Anda hari ini untuk dunia yang semakin inklusif.',
      badgeText: 'Ruang Ramah Inklusi',
      imageUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuCnucSyhw0sfj_c-h6O2Znlb3ozS-vPrzS5CfIbAMBdPREb5mJXyt1jIK07_qPgzwTomergfj2frpUDxkh5SuDGZi5MgQoyo_2yJBRE502l8tK-AhIb6WIHziViWdoxY73msnVY3R2BW8PdGygESHq74YrIqTtKTNEs_uWieO8bWZaV1BZ-0SISCZ863S99eHArXVm9oD0Kedq2YMkFkRM4d0Q1A118k_z9Q0Fp5hp_',
    ),
  ];

  void setSlide(int index) {
    if (index >= 0 && index < totalSlides && index != _currentSlide) {
      _currentSlide = index;
      notifyListeners();
    }
  }

  /// Pindah ke slide berikutnya. Mengembalikan false jika sudah di slide terakhir.
  bool nextSlide() {
    if (_currentSlide < totalSlides - 1) {
      _currentSlide++;
      notifyListeners();
      return true;
    }
    return false;
  }

  void skipToLast() {
    _currentSlide = totalSlides - 1;
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    await authRepository.setOnboardingCompleted();
  }
}
