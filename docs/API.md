# Kontrak REST API Pelari Kalcer

Aplikasi memakai `RemotePelari KalcerRepository` secara default dengan PostgreSQL
backend yang sudah aktif. Untuk menjalankan mode mock tanpa backend, gunakan:

```
flutter run --dart-define=USE_MOCK=true
```

API default lokal: `http://10.0.2.2:3000/v1` untuk Android emulator dan
`http://localhost:3000/v1` untuk iOS simulator, desktop, atau web. Untuk server
lain, berikan `--dart-define=API_BASE_URL=https://api.domainmu.com/v1`.
Panduan menjalankan backend Node.js ada di [README.md](../README.md).

Semua respons JSON boleh dibungkus `{ "data": ... }` atau langsung objek/array.
Endpoint yang butuh identitas pengguna menerima token dari endpoint login melalui
header `Authorization: Bearer <token>`. Error: kembalikan status 4xx/5xx dengan
body `{ "message": "teks untuk pengguna" }`.

| Method | Path | Keterangan |
|---|---|---|
| GET | `/health` | Status server (di luar prefix `/v1`) |
| POST | `/auth/register` | Body: `name, email, password, role`; membuat akun PostgreSQL |
| POST | `/auth/login` | Body: `email, password` → `user, token` |
| PUT | `/auth/me` | Ubah nama akun login |
| GET | `/events?q=&distance=` | Daftar event |
| GET | `/events/organizer/me` | Event yang dibuat penyelenggara |
| POST | `/events` | Buat event (body berisi event dan `categories[]`) |
| PUT | `/events/{id}` | Ubah event milik penyelenggara; kategori yang punya peserta tidak dapat dihapus atau dikurangi kuotanya |
| DELETE | `/events/{id}` | Hapus event milik penyelenggara jika belum memiliki peserta atau foto |
| POST | `/registrations` | Body: `eventId, categoryId, registrationPrice, runnerName, jerseySize, paymentMethod` → Registration |
| GET | `/registrations/me` | Tiket milik pengguna |
| GET | `/photos?eventId=&bib=&spot=` | Cari foto (tanpa foto `hidden`; sertakan `purchased` per pengguna) |
| POST | `/orders` | Body: `photoIds[], paymentMethod` → PhotoOrder |
| GET | `/orders/me/photos` | Foto yang sudah dibeli (URL tanpa watermark) |
| POST | `/photos/{id}/report` | Body: `reason` (lihat `PhotoReportReasons`) |
| POST | `/photos` | multipart: `eventId, spot, bibs("1001,1007"), price, photographerName, file` |
| GET | `/photographers/me/photos` | Foto milik fotografer |
| GET | `/photographers/me/stats` | `totalPhotos, totalSold, grossRevenue, netRevenue` |

## Bentuk objek

**Event**
```json
{
  "id": "e1", "name": "Surabaya Sunrise Fun Run", "description": "...",
  "imageUrl": "https://...", "date": "2026-12-20T05:00:00+07:00",
  "city": "Surabaya", "venue": "Taman Bungkul", "organizer": "...",
  "routeInfo": "...", "facilities": ["Jersey", "Medali"],
  "photoSpots": ["Start", "KM 1", "Finish Line"],
  "categories": [
    { "id": "e1-5k", "name": "5K Fun Run", "distanceKm": 5, "price": 125000, "quota": 800, "registered": 530 }
  ]
}
```

`routeInfo` may separate route points with `→`, `->`, `➜`, `⇒`, or a spaced
dash (` - `, ` – `, ` — `). When it does, those points become the shared
photo-location options for runner search and photographer uploads. If the
route has no separators, `photoSpots` remains the fallback list. Uploaded
`spot` values must match one of these options.

**Registration**
`id, eventId, eventName, eventDate, venue, city, categoryName, bib, runnerName, runnerEmail, jerseySize, amount, paymentMethod, code, createdAt`

**Photo**
`id, eventId, eventName, spot, photographerEmail, photographerName, imageUrl, bibs[], price, takenAt, soldCount, hidden, purchased`

**PhotoOrder**
`id, total, photoCount, paymentMethod, createdAt`

## Catatan untuk backend

- `imageUrl` pada hasil pencarian sebaiknya versi kecil **berwatermark** yang dibuat server.
  Versi asli hanya dikembalikan lewat `/orders/me/photos` setelah pembayaran terverifikasi.
- Pembayaran di aplikasi masih simulasi (`showPaymentSheet`). Untuk produksi, buat transaksi
  di server (mis. Midtrans/Xendit) dan tandai pesanan lunas lewat webhook.
- Biaya pendaftaran satu nilai per event: gunakan harga kategori terendah yang dikonfigurasi
  sebagai `registrationPrice` untuk semua kategori. Server harus menghitung/validasi nilainya
  dari data event, bukan mempercayai nilai kiriman klien.
- Laporan `PhotoReportReasons.hideMe` sebaiknya langsung menyembunyikan foto dari pencarian.
- Backend contoh di `backend/` memakai PostgreSQL, mengisi dua event demo, dan
  mengimplementasikan endpoint di atas. Backend ini ditujukan untuk pengembangan;
  batasan pembayaran simulasi dan penyimpanan foto dijelaskan di README.
