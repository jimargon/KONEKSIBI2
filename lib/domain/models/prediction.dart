/// Model Domain Prediction / Hasil Inferensi Gestur Kamera (PRD Isyarat Bagian 10)
class Prediction {
  final String label;
  final double confidence;
  final DateTime waktu;

  const Prediction({
    required this.label,
    required this.confidence,
    required this.waktu,
  });

  bool isConfident(double threshold) => confidence >= threshold;

  @override
  String toString() => 'Prediction($label, ${(confidence * 100).toStringAsFixed(1)}%)';
}

