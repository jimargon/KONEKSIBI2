import '../bisindo_classifier.dart';

/// Di luar web penerjemah langsung belum tersedia.
bool get titikTanganTersedia => false;
void mulaiTitikTangan() {}
void berhentiTitikTangan() {}
String get statusTitikTangan => 'Penerjemah langsung saat ini khusus web.';
List<List<TitikTangan>> titikTanganTerbaru() => const [];
({List<List<TitikTangan>> tangan, double lebarVideo, double tinggiVideo})
    bingkaiTitikTanganTerbaru() =>
        (tangan: const [], lebarVideo: 0, tinggiVideo: 0);
({String label, double skor, int pada})? sapaanTerbaru() => null;
