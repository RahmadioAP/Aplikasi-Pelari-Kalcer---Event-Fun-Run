# Pelari Kalcer App

Pelari Kalcer merupakan aplikasi mobile berbasis Flutter yang dirancang bagi pengguna dalam mencari informasi dan mengikuti kegiatan event fun run. Pengguna dapat menjelajahi berbagai event lari dan memperoleh foto kalcer saat berlari


## Prepare

- **PostgreSQL** untuk database
- **Node.js `>= 22.13`** untuk backend
- **Flutter SDK** dengan **Dart `^3.9.2`** untuk frontend

## Struktur Proyek

```text
.
├── database/   # Skema tabel & data awal PostgreSQL (postgresql.sql)
├── backend/    # REST API server (Node.js + Express)
└── frontend/   # Aplikasi mobile/web (Flutter)
```

---

## Setup & Menjalankan Proyek

### Database (`database/`)

- Pastikan layanan PostgreSQL sudah aktif di komputer Anda.
- Dari folder root proyek, buat database baru dan import skema beserta data awal dari `database/postgresql.sql`:
  ```zsh
  createdb -U postgres pelari_kalcer
  psql -U postgres -d pelari_kalcer -f database/postgresql.sql
  ```
- Sesuaikan `-U postgres` dengan username PostgreSQL Anda; nama database, username, dan password inilah yang akan digunakan pada `POSTGRES_URL` di konfigurasi backend.

### Backend (`backend/`)

- Masuk ke folder `backend/`, install dependensi, lalu salin template environment:
  ```zsh
  cd backend
  npm install
  cp .env.example .env
  ```
- Buka `backend/.env` dan lengkapi konfigurasi utamanya:
  - **`POSTGRES_URL`** — sambungkan ke database PostgreSQL yang sudah disiapkan di atas:
    ```env
    POSTGRES_URL=postgresql://postgres:PASSWORD_ANDA@127.0.0.1:5432/pelari_kalcer
    ```
  - **`AUTH_TOKEN_SECRET`** — isi dengan string acak minimal 32 byte (dapat dibuat lewat `openssl rand -base64 48`).
  - Pengaturan default lain (`PORT=3000`, `HOST=127.0.0.1`, `UPLOAD_DIR=./uploads`, `PLATFORM_FEE_PERCENT=10`, `CORS_ORIGIN=*`) sudah siap dipakai untuk pengembangan lokal.
- Jalankan server backend dan biarkan terminal ini tetap aktif agar dapat dihubungi oleh frontend:
  ```zsh
  npm run dev
  ```
- Pastikan server merespons dengan membuka `http://localhost:3000/health` (atau `http://127.0.0.1:3000/health`).

### Frontend (`frontend/`)

- Buka tab atau jendela terminal baru, masuk ke folder `frontend/`, unduh dependensi, lalu jalankan aplikasi:
  ```zsh
  cd frontend
  flutter pub get
  flutter run
  ```
- Secara default, aplikasi langsung terhubung ke backend yang sedang aktif:
  - **Android Emulator** mengakses `http://10.0.2.2:3000/v1`
  - **iOS Simulator / Desktop / Web** mengakses `http://localhost:3000/v1`
- Untuk menjalankan di **perangkat fisik**, ubah `HOST=0.0.0.0` di `backend/.env`, restart backend, lalu jalankan Flutter dengan alamat IP komputer Anda:
  ```zsh
  flutter run --dart-define=API_BASE_URL=http://<IP_KOMPUTER>:3000/v1
  ```
- Untuk mencoba aplikasi **tanpa backend dan PostgreSQL**, aktifkan mode mock:
  ```zsh
  flutter run --dart-define=USE_MOCK=true
  ```

---

## Pengujian

- Jalankan unit test backend dari folder `backend/`:
  ```zsh
  npm test
  ```
- Jalankan test Flutter dari folder `frontend/`:
  ```zsh
  flutter test
  ```
