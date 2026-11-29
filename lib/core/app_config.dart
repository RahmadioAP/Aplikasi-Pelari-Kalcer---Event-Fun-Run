/// Konfigurasi global Pelari Kalcer.
///
/// Mode dummy (default) membuat aplikasi langsung jalan tanpa server.
/// Untuk memakai backend sendiri:
///   flutter run --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=https://api.domainmu.com/v1
class AppConfig {
  static const bool useMock = bool.fromEnvironment('USE_MOCK', defaultValue: true);
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.pelariKalcer.example/v1',
  );

  /// Potongan platform dari tiap penjualan foto (persen).
  static const int platformFeePercent = 10;

  /// Metode pembayaran pada simulasi checkout.
  static const List<String> paymentMethods = ['QRIS', 'Virtual Account', 'E-Wallet'];

  static const int minPhotoPrice = 5000;
  static const int maxPhotoPrice = 100000;
  static const int defaultPhotoPrice = 15000;
}
