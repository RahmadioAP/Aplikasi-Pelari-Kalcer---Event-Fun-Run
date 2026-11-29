# Pelari Kalcer 🏃📸

Aplikasi mobile **event lari (fun run)** dengan **marketplace foto** untuk fotografer yang memotret pelari.
Dibangun dengan Flutter, dimodifikasi dari proyek Event-Booker (arsitektur Cubit + repository dipertahankan).

## Fitur

**Pelari**
- Jelajah & cari event (filter jarak 3K/5K/10K/21K), detail event, kategori, rute, fasilitas, titik foto.
- Daftar event, pilih kategori & ukuran jersey, checkout (simulasi), **tiket digital QR + nomor BIB**.
- **Cari foto** dengan event + nomor BIB + lokasi, beli satu/banyak foto (watermark hilang setelah beli), galeri "Foto saya".
- Privasi: laporkan foto / minta foto disembunyikan.

**Fotografer**
- Dashboard: foto diunggah, terjual, pendapatan kotor & bersih (potongan platform 10%).
- Unggah foto per event, titik lokasi, tag nomor BIB, dan harga.
- Ganti peran Pelari ⇄ Fotografer dari menu Profil.

## Menjalankan

```bash
flutter pub get
flutter run                       # mode dummy (tanpa server)
```

Mode backend sendiri (struktur sudah disiapkan, lihat `docs/API.md`):

```bash
flutter run --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=https://api.domainmu.com/v1
```

Mode demo: login lalu buka tab **Foto**, pilih *Pelari Kalcer Season Opening Run*, isi BIB `1001`.

## Struktur

```
lib/
  core/        tema, format, widget bersama, ApiClient, LoadCubit
  data/
    local/     SQLite (akun), SessionManager
    model/     models.dart (event, tiket, foto, ...), user_model.dart
    repo/      Pelari KalcerRepository (abstract) + Mock + Remote, AuthRepository
  features/    auth, onboarding, runner, photographer, profile
```

## Catatan

- Data dummy ada di memori: tiket/foto yang dibuat akan hilang saat aplikasi ditutup. Akun tetap tersimpan (SQLite).
- Autentikasi masih lokal; kata sandi di-hash SHA-256. Untuk produksi pindahkan ke server (JWT).
- Pencarian foto memakai nomor BIB (bukan pengenalan wajah) untuk menjaga privasi.
- Gambar dummy diambil dari picsum.photos (butuh internet).
- Package Android/iOS: `com.pelari_kalcer.app`.
