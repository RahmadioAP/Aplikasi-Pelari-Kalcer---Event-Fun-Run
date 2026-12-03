# Pelari Kalcer App

Aplikasi Flutter untuk menemukan event lari, mendaftar, dan mencari foto berdasarkan nomor BIB. Secara default aplikasi memakai repository mock sehingga dapat dijalankan tanpa backend.

### Frontend use Flutter

### Backend use Node.js

Backend REST tersedia di folder `backend/`. Persyaratan: Node.js 22.13 atau lebih baru dan PostgreSQL 12+.

```sql
CREATE ROLE pelari WITH LOGIN PASSWORD 'ganti_dengan_password_kuat';
CREATE DATABASE pelari_kalcer OWNER pelari;
```

Server berjalan di `http://localhost:3000`; cek `http://localhost:3000/health`.

### Database use Postgresql





