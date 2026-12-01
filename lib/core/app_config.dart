import 'package:flutter/foundation.dart';

/// Konfigurasi global Pelari Kalcer.
///
/// Backend PostgreSQL menjadi mode default.
/// Untuk menjalankan aplikasi dengan data dummy tanpa server:
///   flutter run --dart-define=USE_MOCK=true
/// Android emulator memakai 10.0.2.2; platform lain memakai localhost.
class AppConfig {
  static const bool useMock = bool.fromEnvironment(
    'USE_MOCK',
    defaultValue: false,
  );
  static const String _configuredBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_configuredBaseUrl.isNotEmpty) return _configuredBaseUrl;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000/v1';
    }
    return 'http://localhost:3000/v1';
  }

  /// Potongan platform dari tiap penjualan foto (persen).
  static const int platformFeePercent = 10;

  /// Metode pembayaran pada simulasi checkout.
  static const List<String> paymentMethods = ['QRIS', 'Virtual Account', 'E-Wallet'];

  static const int minPhotoPrice = 5000;
  static const int maxPhotoPrice = 100000;
  static const int defaultPhotoPrice = 15000;
}
