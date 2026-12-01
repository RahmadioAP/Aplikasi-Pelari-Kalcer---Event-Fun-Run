import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/format.dart';

class AppLocaleController extends ValueNotifier<Locale> {
  AppLocaleController._() : super(const Locale('id'));

  static final instance = AppLocaleController._();
  static const _preferenceKey = 'pelari_kalcer_locale';
  static const supportedLocales = [Locale('id'), Locale('en')];

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    final languageCode = preferences.getString(_preferenceKey);
    if (supportedLocales.any((locale) => locale.languageCode == languageCode)) {
      value = Locale(languageCode!);
    }
  }

  Future<void> setLocale(Locale locale) async {
    final languageCode = locale.languageCode;
    if (!supportedLocales.any((item) => item.languageCode == languageCode)) {
      throw ArgumentError.value(locale, 'locale', 'Unsupported app language');
    }
    if (value.languageCode == languageCode) return;

    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(_preferenceKey, languageCode);
    if (!saved) throw StateError('The selected language could not be saved.');
    value = Locale(languageCode);
  }
}

extension AppLocalizationContext on BuildContext {
  String get languageCode => Localizations.localeOf(this).languageCode;

  String tr(String source, [Map<String, Object?> replacements = const {}]) {
    return translateAppString(source, languageCode, replacements);
  }

  String money(int amount, {bool freeWhenZero = true}) =>
      rupiah(amount, languageCode: languageCode, freeWhenZero: freeWhenZero);

  String shortDate(DateTime date) =>
      tanggalPendek(date, languageCode: languageCode);

  String fullDate(DateTime date) =>
      hariTanggal(date, languageCode: languageCode);
}

String translateAppString(
  String source,
  String languageCode, [
  Map<String, Object?> replacements = const {},
]) {
  var result = languageCode == 'en'
      ? _englishTranslations[source] ?? source
      : source;
  for (final entry in replacements.entries) {
    result = result.replaceAll('{${entry.key}}', '${entry.value}');
  }
  return result;
}

const _englishTranslations = <String, String>{
  'Lewati': 'Skip',
  'Temukan event lari': 'Discover running events',
  'Fun run, 5K, 10K sampai half marathon di kotamu. Cari, bandingkan, lalu daftar.':
      'Find fun runs, 5K, 10K, and half marathons in your city. Compare events and register.',
  'Tiket digital & nomor BIB': 'Digital tickets & BIB numbers',
  'Bayar mudah, tiket QR dan nomor BIB langsung ada di ponselmu.':
      'Pay easily and keep your QR ticket and BIB number on your phone.',
  'Foto larimu, langsung ketemu': 'Find your race photos instantly',
  'Cari foto dengan nomor BIB. Fotografer dapat penghasilan dari tiap jepretan.':
      'Find photos with your BIB number. Photographers earn from every shot.',
  'Mulai': 'Get started',
  'Lanjut': 'Next',
  'Selamat datang!': 'Welcome!',
  'Masuk untuk ikut event lari dan temukan fotomu.':
      'Sign in to join running events and find your photos.',
  'Email wajib diisi': 'Email is required',
  'Format email tidak valid': 'Enter a valid email address',
  'Kata sandi': 'Password',
  'Kata sandi wajib diisi': 'Password is required',
  'Masuk': 'Sign in',
  'Belum punya akun? ': "Don't have an account? ",
  'Daftar sekarang': 'Sign up',
  'Gagal masuk': 'Sign-in failed',
  'Buat akun Pelari Kalcer': 'Create a Pelari Kalcer account',
  'Pilih peranmu. Kamu bisa ganti kapan saja di menu Profil.':
      'Choose your role. You can change it anytime from Profile.',
  'Daftar sebagai': 'Sign up as',
  'Pelari': 'Runner',
  'Fotografer': 'Photographer',
  'Ikut event & beli foto': 'Join events & buy photos',
  'Jual foto pelari': 'Sell runners’ photos',
  'Nama lengkap': 'Full name',
  'Nama minimal 3 karakter': 'Name must be at least 3 characters',
  'Minimal 6 karakter': 'Must be at least 6 characters',
  'Lemah': 'Weak',
  'Cukup': 'Fair',
  'Kuat': 'Strong',
  'Daftar': 'Sign up',
  'Sudah punya akun? ': 'Already have an account? ',
  'Gagal mendaftar': 'Sign-up failed',
  'Dashboard': 'Dashboard',
  'Kamera': 'Camera',
  'Unggah': 'Upload',
  'Upload': 'Upload',
  'Events': 'Events',
  'Photos': 'Photos',
  'Tickets': 'Tickets',
  'Lari': 'Run',
  'Lari Saya': 'My Run',
  'Rekam rute dan progres larimu': 'Record your route and running progress',
  'Aktifkan layanan lokasi untuk merekam lari.':
      'Turn on location services to track your run.',
  'Aktifkan layanan lokasi untuk menampilkan posisi dan merekam lari.':
      'Turn on location services to show your position and record a run.',
  'Izin lokasi diperlukan untuk melihat posisi.':
      'Location permission is required to show your position.',
  'Menyiapkan GPS…': 'Preparing GPS…',
  'Mencari sinyal GPS…': 'Waiting for GPS signal…',
  'Komponen GPS belum aktif. Jalankan ulang aplikasi dengan build terbaru.':
      'GPS is unavailable. Restart the app using the latest build.',
  'Izin lokasi diperlukan untuk merekam rute.':
      'Location permission is required to record your route.',
  'Gagal mendapatkan lokasi: {error}': 'Could not get your location: {error}',
  'Pelacakan GPS terhenti: {error}': 'GPS tracking stopped: {error}',
  'Siap berlari': 'Ready to run',
  'Sedang berlari': 'Running',
  'Dijeda': 'Paused',
  'Lari selesai': 'Run complete',
  'Mulai lari untuk merekam waktu dan rute GPS.':
      'Start running to record time and your GPS route.',
  'Lari sedang direkam. Kamu bisa menjeda atau menyelesaikan sesi.':
      'Your run is being recorded. You can pause or finish the session.',
  'Sesi dijeda. Waktu dan rute akan berlanjut saat kamu melanjutkan.':
      'Your session is paused. Time and route recording resume when you do.',
  'Sesi lari selesai. Mulai sesi baru jika ingin berlari lagi.':
      'Your run is complete. Start a new session to run again.',
  'Peta OpenStreetMap · Medan': 'OpenStreetMap · Medan',
  'Akurasi GPS ±{meters} m': 'GPS accuracy ±{meters} m',
  'WAKTU': 'TIME',
  'JARAK': 'DISTANCE',
  'PACE': 'PACE',
  'Mulai lari': 'Start run',
  'Jeda': 'Pause',
  'Lanjutkan': 'Resume',
  'Lari lagi': 'Run again',
  'Lokasi digunakan untuk merekam rute lari selama sesi berlangsung.':
      'Your location is used to record your route during this run.',
  'Profile': 'Profile',
  'Edit nama': 'Edit name',
  'Ganti foto profil': 'Change profile photo',
  'Simpan': 'Save',
  'Nama wajib diisi': 'Name is required',
  'Profil berhasil diperbarui': 'Profile updated',
  'Gagal memperbarui profil: {error}': 'Could not update profile: {error}',
  'Reset': 'Reset',
  'Cari event, kota, lokasi...': 'Search events, city, location...',
  'Semua': 'All',
  'Event Mendatang': 'Upcoming events',
  'Event Selesai': 'Past events',
  'Detail event': 'Event details',
  'Ubah event': 'Edit event',
  'Hapus event': 'Delete event',
  'Hapus event?': 'Delete event?',
  'Hapus': 'Delete',
  'Yakin ingin menghapus event {name}? Event yang memiliki peserta atau foto tidak dapat dihapus.':
      'Delete {name}? Events with registrations or photos cannot be deleted.',
  'Event berhasil dihapus.': 'Event deleted successfully.',
  'Event berhasil diperbarui dan tampil untuk pelari.':
      'Event updated and is now visible to runners.',
  'Tanggal dan waktu': 'Date and time',
  'Titik foto': 'Photo spots',
  'Kategori dan kuota': 'Categories and quota',
  'Terdaftar {registered} dari {quota}': '{registered} of {quota} registered',
  'Belum ada deskripsi.': 'No description yet.',
  'Belum ada informasi rute.': 'No route information yet.',
  'Belum ada data.': 'No data yet.',
  'Event tersedia untuk diikuti': 'Events available to join',
  'Cek kembali nanti': 'Check back later',
  'Kuota tidak boleh kurang dari jumlah peserta terdaftar.':
      'Quota cannot be lower than the number of registered participants.',
  'Simpan perubahan': 'Save changes',
  'Tidak bisa menghapus event yang memiliki peserta atau foto terkait.':
      'Events with registrations or photos cannot be deleted.',
  'Tidak ada pendaftaran terbuka': 'No registrations open',
  'Event tidak ditemukan.\nCoba kata kunci atau jarak lain.':
      'No events found.\nTry another keyword or distance.',
  'Foto tersedia': 'Photos available',
  'mulai {price}': 'from {price}',
  'Lihat detail & daftar sekarang': 'View details & register',
  'Lokasi': 'Location',
  'Penyelenggara': 'Organizer',
  'PENYELENGGARA': 'ORGANIZER',
  'Buat & kelola event': 'Create & manage events',
  'Start {time} WIB': 'Starts at {time} WIB',
  'Daftar Sekarang': 'Register now',
  'Ketuk untuk detail': 'Tap for details',
  'Pendaftaran telah ditutup': 'Registration is closed',
  'Pendaftaran': 'Registration',
  'Kuota penuh': 'Sold out',
  'Sisa {count} slot': '{count} spots left',
  'Tiket saya': 'My tickets',
  'Foto saya': 'My photos',
  'Pembayaran berhasil! Sampai jumpa di garis start.':
      'Payment successful! See you at the starting line.',
  'NOMOR BIB': 'BIB NUMBER',
  'Tunjukkan QR ini saat pengambilan race pack':
      'Show this QR code when collecting your race pack',
  'Cari Foto Kalcermu': 'Find your race photos',
  'Cari foto': 'Search photos',
  'Pilih event dulu.': 'Select an event first.',
  'Beli {count} foto': 'Buy {count} photos',
  '{count} foto berhasil dibeli. Lihat di "Foto saya".':
      '{count} photos purchased. Find them in "My photos".',
  'Mode demo: pilih "Pelari Kalcer Season Opening Run" lalu coba BIB 1001.':
      'Demo: select "Pelari Kalcer Season Opening Run" and try BIB 1001.',
  'Foto ini sudah kamu miliki': 'You already own this photo',
  'Foto berhasil dibeli. Watermark sudah dihapus.':
      'Photo purchased. The watermark has been removed.',
  'Privasi & laporan': 'Privacy & report',
  'Privasi foto': 'Photo privacy',
  'Sembunyikan foto saya': 'Hide my photo',
  'Sembunyikan': 'Hide',
  'Jika Anda ada di foto ini dan tidak ingin dipublikasikan, sembunyikan foto dari pencarian pelari.':
      'If you are in this photo and do not want it published, hide the photo from runner searches.',
  'Foto ini akan disembunyikan dari hasil pencarian semua pelari. Permintaan ini tidak dapat dibatalkan dari aplikasi.':
      'This photo will be hidden from all runner search results. This request cannot be cancelled in the app.',
  'Foto berhasil disembunyikan.': 'Photo hidden successfully.',
  'Kami menghormati privasi pelari. Permintaan sembunyikan akan langsung menghapus foto dari pencarian.':
      'We respect runners’ privacy. Photo hide requests are processed immediately and remove the photo from search.',
  'Terima kasih, laporanmu sudah kami terima.':
      'Thank you. Your report has been received.',
  'Beli foto': 'Buy photo',
  'Unggah foto': 'Upload photos',
  'Cari dan pilih event': 'Search and select an event',
  'Etika fotografer: potret hanya di area publik event, jangan unggah foto yang merendahkan, dan hormati permintaan pelari untuk menyembunyikan foto.':
      'Photographer guidelines: take photos only in public event areas, do not upload demeaning photos, and respect runners’ requests to hide their photos.',
  'Event': 'Event',
  'Titik lokasi foto': 'Photo location',
  'Nomor BIB di foto': 'BIB numbers in photo',
  'contoh: 1001, 1007': 'e.g. 1001, 1007',
  'Pisahkan dengan koma. Tag ini dipakai pelari untuk menemukan foto.':
      'Separate numbers with commas. Runners use these tags to find their photos.',
  'Harga per foto (Rp)': 'Price per photo (IDR)',
  'Galeri': 'Gallery',
  '{count} foto dipilih': '{count} photos selected',
  'Unggah {count} foto': 'Upload {count} photos',
  'Mengunggah {done}/{count}': 'Uploading {done}/{count}',
  'Tidak bisa membuka galeri: {error}': 'Could not open gallery: {error}',
  '{count} foto dari kamera siap diunggah.':
      '{count} camera photos are ready to upload.',
  'Pilih event dan titik lokasi dulu.':
      'Select an event and photo location first.',
  'Pilih minimal satu foto.': 'Select at least one photo.',
  'Harga harus antara {min} dan {max}.':
      'Price must be between {min} and {max}.',
  '{count} foto berhasil diunggah.': '{count} photos uploaded successfully.',
  'Foto {count} tersimpan di Galeri ✓': 'Photo {count} saved to Gallery ✓',
  'Foto tersimpan di aplikasi, tetapi gagal ditambahkan ke Galeri: {error}':
      'Photo saved in the app, but could not be added to Gallery: {error}',
  'Gagal memotret: {error}': 'Could not take photo: {error}',
  'Mempersiapkan kamera…': 'Preparing camera…',
  'Buka Pengaturan': 'Open Settings',
  'Izinkan Kamera': 'Allow Camera',
  'Coba Lagi': 'Try Again',
  'Izin kamera ditolak. Coba lagi atau aktifkan di Pengaturan.':
      'Camera permission denied. Try again or enable it in Settings.',
  'Izin mikrofon ditolak (audio kamera).':
      'Microphone permission denied (camera audio).',
  'Mode Gelap': 'Dark mode',
  'Notifikasi Event': 'Event notifications',
  'Bahasa': 'Language',
  'Atur bahasa aplikasi': 'Choose the app language',
  'Bahasa gagal disimpan: {error}':
      'Could not save language preference: {error}',
  'Notifikasi event diaktifkan': 'Event notifications enabled',
  'Notifikasi dimatikan': 'Notifications disabled',
  'Disalin: {value}': 'Copied: {value}',
  'Keluar dari akun?': 'Log out?',
  'Kamu perlu masuk kembali untuk mengakses tiket dan fotomu.':
      'You will need to sign in again to access your tickets and photos.',
  'Batal': 'Cancel',
  'Keluar': 'Log out',
  'Total foto diunggah: {count}': 'Photos uploaded: {count}',
  'Total foto terjual: {count}': 'Photos sold: {count}',
  'Pendapatan bersih: {amount}': 'Net earnings: {amount}',
  'Daftar event untuk mendapatkan nomor BIB.':
      'Register for an event to get a BIB number.',
  'Foto': 'Photos',
  'Terjual': 'Sold',
  'Pendapatan': 'Earnings',
  'Tiket': 'Tickets',
  'Foto Saya': 'My photos',
  'BIB Aktif': 'Active BIB',
  'Kartu ID': 'ID card',
  'Salin ID': 'Copy ID',
  'Tutup': 'Close',
  'Disalin': 'Copied',
  'Tidak ada data.': 'No data yet.',
  'Coba lagi': 'Try again',
  'Gratis': 'Free',
  'Email sudah terdaftar. Silakan masuk.':
      'This email is already registered. Please sign in.',
  'Email atau kata sandi salah.': 'Incorrect email or password.',
  'Pendaftaran event ini sudah ditutup.':
      'Registration for this event is closed.',
  'Kuota kategori {category} sudah penuh.':
      'The {category} category is sold out.',
  'Kamu sudah terdaftar di event ini.':
      'You are already registered for this event.',
  'Tidak bisa terhubung ke server. Periksa koneksi internet kamu.':
      'Could not connect to the server. Check your internet connection.',
  'Mode simulasi: tidak ada uang sungguhan yang dipotong.':
      'Simulation only: no real money will be charged.',
  'Bayar {amount}': 'Pay {amount}',
  'Open Registrasi': 'Registration open',
  'FOTOGRAFER': 'PHOTOGRAPHER',
  'PELARI KALCER': 'KALCER RUNNER',
  'Mau ': 'Looking for a ',
  'kemana pekan ini?': 'run this week?',
  'Tentang Event': 'About this event',
  'Kategori & Harga': 'Categories & prices',
  'Rute': 'Route',
  'Open': 'Open',
  'Pilih kategori': 'Choose a category',
  'Tidak ada kategori tersedia.': 'No category is available.',
  'Ukuran jersey': 'Jersey size',
  'Data peserta': 'Participant details',
  'Pilih kategori dulu': 'Choose a category first',
  'Beli {count} foto • {amount}': 'Buy {count} photos • {amount}',
  'Beli foto • {amount}': 'Buy photo • {amount}',
  'Foto belum ditemukan.\nFotografer mungkin belum mengunggah. Coba lagi nanti atau ubah BIB/lokasi.':
      'No photos found.\nThe photographer may not have uploaded them yet. Try again later or change the BIB/location.',
  'Pilih event dan masukkan nomor BIB-mu untuk menemukan foto larimu.':
      'Select an event and enter your BIB number to find your race photos.',
  'Dimiliki': 'Owned',
  'Peserta': 'Participant',
  'Jersey': 'Jersey',
  'Pembayaran': 'Payment',
  'Simpan nomor BIB-mu. Setelah event, pakai nomor ini untuk mencari fotomu di menu Foto.':
      'Save your BIB number. After the event, use it to find your photos in Photos.',
  'Pakai {count} foto': 'Use {count} photos',
  '{count} foto': '{count} photos',
  'Nyala': 'On',
  'Mati': 'Off',
  'Otomatis': 'Auto',
  'Izin kamera ditolak secara permanen. Aktifkan di Pengaturan aplikasi.':
      'Camera permission is permanently denied. Enable it in app settings.',
  'Izin kamera diperlukan untuk menggunakan fitur ini.':
      'Camera permission is required to use this feature.',
  'Tidak ada kamera yang tersedia pada perangkat ini.':
      'No camera is available on this device.',
  'Harga satuan': 'Unit price',
  'Total penjualan': 'Total sales',
  'Nomor BIB Terdeteksi': 'BIB numbers detected',
  'Pantau penjualan & kelola galeri fotomu':
      'Track sales and manage your photo gallery',
  'Foto Pelari Kalcer Fun Run': 'Pelari Kalcer Fun Run photos',
  'Disembunyikan': 'Hidden',
  '{count} terjual': '{count} sold',
  'Email disalin!': 'Email copied!',
  'Pendaftaran dibuka': 'Registration open',
  'Pendaftaran ditutup': 'Registration closed',
  'Pendapatan Kotor': 'Gross earnings',
  'Pendapatan Bersih': 'Net earnings',
  'Diunggah': 'Uploaded',
  'Potongan': 'Fee',
  'Belum terjual': 'Unsold',
  'Terbaru': 'Newest',
  'Terlaris': 'Best-selling',
  'Rp •••••••': 'IDR •••••••',
  'Halo, {name}!': 'Hello, {name}!',
  'Belum ada foto.\nBuka tab Upload untuk menambahkan foto event pertamamu.':
      'No photos yet.\nOpen the Upload tab to add your first event photos.',
  'Tidak ada foto pada filter ini.': 'No photos match this filter.',
  'Tampilkan semua': 'Show all',
  'Nomor BIB': 'BIB number',
  'Jersey resmi event dengan bahan dry-fit nyaman untuk berlari.':
      'Official event jersey made from comfortable dry-fit fabric.',
  'Medali finisher eksklusif diberikan saat mencapai garis finish.':
      'An exclusive finisher medal is awarded at the finish line.',
  'Nomor dada (BIB) resmi peserta untuk identifikasi & pencarian foto.':
      'Official participant BIB number for identification and photo searches.',
  'Titik hidrasi air mineral & isotonik tersedia di sepanjang rute.':
      'Water and isotonic drink stations are available along the route.',
  'Dokumentasi fotografer resmi yang dapat dicari lewat nomor BIB.':
      'Official event photos can be found using your BIB number.',
  'Medical station & P3K siaga penuh di area start, rute, dan finish.':
      'Medical stations and first aid are available at the start, along the route, and at the finish.',
  'Refreshment & buah segar tersedia di area finish untuk pemulihan.':
      'Refreshments and fresh fruit are available at the finish for recovery.',
  'Layanan penitipan barang aman selama kamu berlari di lintasan.':
      'Secure baggage storage is available while you run.',
  'Fasilitas resmi yang sudah termasuk dalam paket pendaftaran.':
      'Official facilities included in the registration package.',
  'Gagal membuka kamera: {error}': 'Could not open camera: {error}',
  'Error kamera [{code}]: {description}':
      'Camera error [{code}]: {description}',
  'Belum ada tiket event terdaftar.': 'No event tickets registered yet.',
  'Kamu terdaftar di {count} event.': 'You are registered for {count} events.',
  'Ketuk label di atas untuk lihat pendapatan kotor':
      'Tap the label above to view gross earnings',
  'Selesai': 'Done',
  'Total sebelum potongan platform {percent}%':
      'Total before the {percent}% platform fee',
  'Saya ada di foto ini dan ingin foto disembunyikan':
      'I am in this photo and would like it hidden',
  'Foto tidak pantas / melanggar privasi':
      'Inappropriate photo / privacy violation',
  'Nomor BIB salah / bukan saya': 'Incorrect BIB number / not me',
  'Virtual Account': 'Virtual account',
  'E-Wallet': 'E-wallet',
  'Kamu belum membeli foto.\nCari fotomu di tab Foto.':
      'You have not purchased any photos yet.\nFind your race photos in the Photos tab.',
  'Buat Event': 'Create event',
  'Pilih fasilitas yang tersedia untuk peserta.':
      'Select the facilities available to participants.',
  'Halo, {name}': 'Hello, {name}',
  'Belum ada event.\nBuat event pertama Anda.':
      'No events yet.\nCreate your first event.',
  'Jarak event harus lebih dari 0 km.':
      'Event distance must be more than 0 km.',
  'Harga pendaftaran tidak valid.': 'Registration fee is invalid.',
  'Kuota peserta harus lebih dari 0.': 'Participant quota must be more than 0.',
  'Minimal satu titik foto harus diisi.':
      'At least one photo location is required.',
  'Tanggal event tidak boleh sudah lewat.':
      'The event date cannot be in the past.',
  'Event berhasil dibuat dan tampil untuk pelari.':
      'The event was created successfully and is visible to runners.',
  'Buat Event Baru': 'Create new event',
  'Nama event': 'Event name',
  'Deskripsi': 'Description',
  'Kota': 'City',
  'Lokasi / venue': 'Location / venue',
  'Informasi rute': 'Route information',
  'Pisahkan titik rute dengan tanda panah (→) agar menjadi pilihan lokasi foto.':
      'Separate route points with arrows (→) to use them as photo location options.',
  'Sampul event': 'Event cover',
  'Unggah gambar': 'Upload image',
  'Fasilitas': 'Facilities',
  'Foto dokumentasi': 'Photo documentation',
  'Water station': 'Water station',
  'Jersey eksklusif': 'Exclusive jersey',
  'Medali finisher': 'Finisher medal',
  'Titik foto (pisahkan koma)': 'Photo locations (separate with commas)',
  'Titik foto cadangan (jika rute tidak memakai panah)':
      'Fallback photo locations (if the route has no arrows)',
  'Nama kategori': 'Category name',
  'Jarak (km)': 'Distance (km)',
  'Harga pendaftaran': 'Registration fee',
  'Kuota peserta': 'Participant quota',
  'Publikasikan Event': 'Publish event',
  '{label} wajib diisi': '{label} is required',
  '{label} harus berupa angka': '{label} must be a number',

  'Beli': 'Buy',
};
