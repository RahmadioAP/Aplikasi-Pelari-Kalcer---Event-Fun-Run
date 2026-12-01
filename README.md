# Pelari Kalcer

Aplikasi Flutter untuk menemukan event lari, mendaftar, dan mencari foto berdasarkan nomor BIB. Secara default aplikasi memakai repository mock sehingga dapat dijalankan tanpa backend.

## Backend Node.js

Backend REST tersedia di folder `backend/`. Persyaratan: Node.js 22.13 atau lebih baru dan MySQL 8+.

Buat database dan pengguna MySQL, misalnya:

```sql
CREATE DATABASE pelari_kalcer CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'pelari'@'localhost' IDENTIFIED BY 'ganti_dengan_password_kuat';
GRANT ALL PRIVILEGES ON pelari_kalcer.* TO 'pelari'@'localhost';
```

Masukkan kredensial itu ke `MYSQL_URL` di `backend/.env`. Jika password berisi
karakter khusus URL, lakukan percent-encoding.

```bash
cd backend
cp .env.example .env
npm install
npm test
npm run dev
```

Server berjalan di `http://localhost:3000`; cek `http://localhost:3000/health`.
Tabel MySQL dan dua event demo dibuat otomatis saat pertama kali dijalankan.
Berkas foto disimpan di `backend/uploads/`. Tes API memakai fixture SQLite sementara
dan tidak memerlukan server MySQL.
Data dari file SQLite lama, jika ada, tidak dipindahkan otomatis; file tersebut
tetap tidak diubah sehingga dapat dicadangkan atau dimigrasikan secara terpisah.

Jalankan Flutter dengan backend:

```bash
# Android emulator (API_BASE_URL default: http://10.0.2.2:3000/v1)
flutter run --dart-define=USE_MOCK=false

# iOS simulator, desktop, atau Flutter web
flutter run --dart-define=USE_MOCK=false \
  --dart-define=API_BASE_URL=http://localhost:3000/v1
```

Untuk perangkat fisik, set `HOST=0.0.0.0` di `backend/.env`, lalu gunakan alamat IP LAN komputer sebagai `API_BASE_URL`, misalnya `http://192.168.1.10:3000/v1`. Pastikan perangkat dan komputer berada di jaringan yang sama.

Kontrak lengkap endpoint dan bentuk JSON ada di [docs/API.md](docs/API.md).

## Batasan keamanan demo

Backend ini untuk pengembangan lokal, bukan deployment publik. Autentikasi aplikasi saat ini masih lokal; API mengandalkan header `X-User-Email` yang dapat dipalsukan klien. Checkout foto juga langsung mencatat pesanan sebagai pembelian karena pembayaran Flutter masih simulasi. Foto unggahan disimpan sebagai file lokal tanpa watermark dan URL-nya dapat diakses langsung. Sebelum dipublikasikan, tambahkan autentikasi server (misalnya JWT), verifikasi pembayaran melalui provider/webhook, penyimpanan foto privat dengan preview ber-watermark, dan konfigurasi HTTPS.

## Menjalankan aplikasi tanpa backend

```bash
flutter pub get
flutter run
```
