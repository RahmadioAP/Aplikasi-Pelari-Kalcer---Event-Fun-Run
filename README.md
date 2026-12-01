# Pelari Kalcer

Aplikasi Flutter untuk menemukan event lari, mendaftar, dan mencari foto berdasarkan nomor BIB. Secara default aplikasi memakai repository mock sehingga dapat dijalankan tanpa backend.

## Backend Node.js

Backend REST tersedia di folder `backend/`. Persyaratan: Node.js 22.13 atau lebih baru dan PostgreSQL 12+.

Buat role dan database PostgreSQL, misalnya:

```bash
psql -U postgres
```

```sql
CREATE ROLE pelari WITH LOGIN PASSWORD 'ganti_dengan_password_kuat';
CREATE DATABASE pelari_kalcer OWNER pelari;
```

Masukkan kredensial itu ke `POSTGRES_URL` di `backend/.env`. Jika password berisi
karakter khusus URL, lakukan percent-encoding.
Atur `AUTH_TOKEN_SECRET` di berkas yang sama menggunakan secret acak minimal
32 byte, misalnya hasil dari `openssl rand -base64 48`.

```bash
cd backend
cp .env.example .env
npm install
npm test
npm run dev
```

Server berjalan di `http://localhost:3000`; cek `http://localhost:3000/health`.
Tabel PostgreSQL, termasuk `users`, dibuat otomatis. Backend menambahkan dua
event demo lama dan 25 event dari katalog mock ke PostgreSQL tanpa menimpa event
yang sudah ada. Skema dan seed yang sama tersedia di `backend/postgresql.sql`
untuk impor manual. Endpoint daftar/login backend menyimpan akun ke PostgreSQL;
kata sandi disimpan dalam bentuk hash scrypt dan sesi memakai token bearer.
Berkas foto disimpan di `backend/uploads/`. Tes API memakai fixture SQLite sementara
dan tidak memerlukan server PostgreSQL. Data yang tersimpan di MySQL tidak dipindahkan
otomatis; ekspor dan migrasikan data tersebut secara terpisah jika masih diperlukan.
Aplikasi tanpa backend masih memakai autentikasi SQLite lokal. Akun SQLite lama
tidak dipindahkan otomatis; buat ulang akun saat memakai backend.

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

Backend ini untuk pengembangan lokal, bukan deployment publik. Checkout foto langsung mencatat pesanan sebagai pembelian karena pembayaran Flutter masih simulasi. Foto unggahan disimpan sebagai file lokal tanpa watermark dan URL-nya dapat diakses langsung. Sebelum dipublikasikan, verifikasi pembayaran melalui provider/webhook, gunakan penyimpanan foto privat dengan preview ber-watermark, dan konfigurasi HTTPS.

## Menjalankan aplikasi tanpa backend

```bash
flutter pub get
flutter run
```
