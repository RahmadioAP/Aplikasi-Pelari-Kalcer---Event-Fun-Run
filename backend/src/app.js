import { randomUUID } from 'node:crypto';
import { mkdir, unlink } from 'node:fs/promises';
import { extname, resolve } from 'node:path';
import express from 'express';
import multer from 'multer';

const reportReasons = new Set([
  'Saya ada di foto ini dan ingin foto disembunyikan',
  'Foto tidak pantas / melanggar privasi',
  'Nomor BIB salah / bukan saya',
]);

class ApiError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

const fail = (status, message) => {
  throw new ApiError(status, message);
};

function requiredText(value, label, maxLength = 200) {
  if (typeof value !== 'string' || value.trim().length === 0) {
    fail(400, `${label} wajib diisi.`);
  }
  const text = value.trim();
  if (text.length > maxLength) fail(400, `${label} terlalu panjang.`);
  return text;
}

function requiredEmail(req) {
  const email = req.get('X-User-Email')?.trim().toLowerCase();
  if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    fail(401, 'Header X-User-Email wajib berisi email yang valid.');
  }
  return email;
}

function nonNegativeNumber(value, label, { minimum = 0, maximum = 100000000 } = {}) {
  const number = Number(value);
  if (!Number.isFinite(number) || number < minimum || number > maximum) {
    fail(400, `${label} tidak valid.`);
  }
  return number;
}

function integerNumber(value, label, options) {
  const number = nonNegativeNumber(value, label, options);
  if (!Number.isInteger(number)) fail(400, `${label} harus berupa bilangan bulat.`);
  return number;
}

function stringList(value, label, maxItems = 30) {
  if (!Array.isArray(value) || value.length > maxItems) {
    fail(400, `${label} tidak valid.`);
  }
  return value.map((item) => requiredText(item, label, 120));
}

function parseJsonList(value) {
  return JSON.parse(value || '[]');
}

function eventJson(db, row) {
  const categories = db
    .prepare(`
      SELECT id, name, distance_km AS distanceKm, price, quota, registered
      FROM categories WHERE event_id = ? ORDER BY distance_km
    `)
    .all(row.id);

  return {
    id: row.id,
    name: row.name,
    description: row.description,
    imageUrl: row.image_url,
    date: row.date,
    city: row.city,
    venue: row.venue,
    organizer: row.organizer,
    routeInfo: row.route_info,
    facilities: parseJsonList(row.facilities),
    photoSpots: parseJsonList(row.photo_spots),
    categories,
  };
}

function findEvent(db, id) {
  const row = db.prepare('SELECT * FROM events WHERE id = ?').get(id);
  return row ? eventJson(db, row) : null;
}

function photoJson(row, purchased = false) {
  return {
    id: row.id,
    eventId: row.event_id,
    eventName: row.event_name,
    spot: row.spot,
    photographerEmail: row.photographer_email,
    photographerName: row.photographer_name,
    imageUrl: row.image_url,
    bibs: parseJsonList(row.bibs),
    price: row.price,
    takenAt: row.taken_at,
    soldCount: row.sold_count,
    hidden: Boolean(row.hidden),
    purchased,
    available: Boolean(row.available),
  };
}

function registrationJson(row) {
  return {
    id: row.id,
    eventId: row.event_id,
    eventName: row.event_name,
    eventDate: row.event_date,
    venue: row.venue,
    city: row.city,
    categoryName: row.category_name,
    bib: row.bib,
    runnerName: row.runner_name,
    runnerEmail: row.runner_email,
    jerseySize: row.jersey_size,
    amount: row.amount,
    paymentMethod: row.payment_method,
    code: row.code,
    createdAt: row.created_at,
  };
}

function inTransaction(db, action) {
  db.exec('BEGIN IMMEDIATE');
  try {
    const result = action();
    db.exec('COMMIT');
    return result;
  } catch (error) {
    db.exec('ROLLBACK');
    throw error;
  }
}

function configureCors(app, corsOrigin) {
  app.use((req, res, next) => {
    const origin = req.get('Origin');
    const allowedOrigins = corsOrigin.split(',').map((item) => item.trim());
    if (allowedOrigins.includes('*')) {
      res.setHeader('Access-Control-Allow-Origin', '*');
    } else if (origin && allowedOrigins.includes(origin)) {
      res.setHeader('Access-Control-Allow-Origin', origin);
      res.setHeader('Vary', 'Origin');
    }
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, X-User-Email, Authorization');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    if (req.method === 'OPTIONS') return res.sendStatus(204);
    next();
  });
}

export async function createApp({
  db,
  uploadDir = './uploads',
  platformFeePercent = 10,
  corsOrigin = '*',
} = {}) {
  if (!db) throw new Error('createApp requires an initialized SQLite database.');
  const uploads = resolve(uploadDir);
  await mkdir(uploads, { recursive: true });

  const app = express();
  configureCors(app, corsOrigin);
  app.use(express.json({ limit: '1mb' }));
  app.use('/uploads', express.static(uploads, { fallthrough: false }));
  app.get('/health', (_req, res) => res.json({ status: 'ok' }));

  const upload = multer({
    storage: multer.diskStorage({
      destination: (_req, _file, callback) => callback(null, uploads),
      filename: (_req, file, callback) => {
        const extension = extname(file.originalname).toLowerCase();
        const safeExtension = ['.jpg', '.jpeg', '.png', '.webp', '.heic'].includes(
          extension,
        )
          ? extension
          : '.img';
        callback(null, `${randomUUID()}${safeExtension}`);
      },
    }),
    limits: { fileSize: 10 * 1024 * 1024, files: 1 },
    fileFilter: (_req, file, callback) => {
      if (!file.mimetype.startsWith('image/')) {
        callback(new ApiError(400, 'File harus berupa gambar.'));
        return;
      }
      callback(null, true);
    },
  });

  app.get('/v1/events', (req, res) => {
    const query = String(req.query.q ?? '').trim().toLowerCase();
    const distance = req.query.distance == null
      ? null
      : nonNegativeNumber(req.query.distance, 'Jarak', { minimum: 1, maximum: 100 });

    const rows = db.prepare('SELECT * FROM events').all();
    const events = rows
      .map((row) => eventJson(db, row))
      .filter((event) => {
        const matchesQuery =
          !query ||
          [event.name, event.city, event.venue].some((value) =>
            value.toLowerCase().includes(query),
          );
        const matchesDistance =
          distance == null ||
          event.categories.some((category) => Math.round(category.distanceKm) === distance);
        return matchesQuery && matchesDistance;
      })
      .sort((a, b) => {
        const aPast = Date.parse(a.date) < Date.now();
        const bPast = Date.parse(b.date) < Date.now();
        if (aPast !== bPast) return aPast ? 1 : -1;
        return aPast
          ? Date.parse(b.date) - Date.parse(a.date)
          : Date.parse(a.date) - Date.parse(b.date);
      });

    res.json({ data: events });
  });

  app.post('/v1/events', (req, res) => {
    const organizerEmail = requiredEmail(req);
    const body = req.body ?? {};
    const name = requiredText(body.name, 'Nama event');
    const city = requiredText(body.city, 'Kota');
    const venue = requiredText(body.venue, 'Lokasi');
    const organizer = requiredText(body.organizer, 'Nama penyelenggara');
    const date = new Date(body.date);
    if (!Number.isFinite(date.getTime())) fail(400, 'Tanggal event tidak valid.');
    if (
      !Array.isArray(body.categories) ||
      body.categories.length === 0 ||
      body.categories.length > 20
    ) {
      fail(400, 'Jumlah kategori event harus antara 1 dan 20.');
    }
    const categories = body.categories.map((category) => ({
      name: requiredText(category.name, 'Nama kategori'),
      distanceKm: nonNegativeNumber(category.distanceKm, 'Jarak', {
        minimum: 0.1,
        maximum: 100,
      }),
      price: integerNumber(category.price, 'Harga'),
      quota: integerNumber(category.quota, 'Kuota', {
        minimum: 1,
        maximum: 1000000,
      }),
    }));
    const facilities = stringList(body.facilities ?? [], 'Fasilitas');
    const photoSpots = stringList(body.photoSpots ?? [], 'Titik foto');
    const id = randomUUID();

    inTransaction(db, () => {
      db.prepare(`
        INSERT INTO events (
          id, name, description, image_url, date, city, venue, organizer,
          route_info, facilities, photo_spots, created_by
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `).run(
        id,
        name,
        String(body.description ?? ''),
        String(body.imageUrl ?? ''),
        date.toISOString(),
        city,
        venue,
        organizer,
        String(body.routeInfo ?? ''),
        JSON.stringify(facilities),
        JSON.stringify(photoSpots),
        organizerEmail,
      );
      const insertCategory = db.prepare(`
        INSERT INTO categories (id, event_id, name, distance_km, price, quota)
        VALUES (?, ?, ?, ?, ?, ?)
      `);
      categories.forEach((category) =>
        insertCategory.run(
          randomUUID(),
          id,
          category.name,
          category.distanceKm,
          category.price,
          category.quota,
        ),
      );
    });

    res.status(201).json({ data: findEvent(db, id) });
  });

  app.post('/v1/registrations', (req, res) => {
    const email = requiredEmail(req);
    const body = req.body ?? {};
    const eventId = requiredText(body.eventId, 'Event');
    const categoryId = requiredText(body.categoryId, 'Kategori');
    const runnerName = requiredText(body.runnerName, 'Nama pelari');
    const jerseySize = requiredText(body.jerseySize, 'Ukuran jersey', 20);
    const paymentMethod = requiredText(body.paymentMethod, 'Metode pembayaran', 50);

    const registration = inTransaction(db, () => {
      const event = findEvent(db, eventId);
      if (!event) fail(404, 'Event tidak ditemukan.');
      if (Date.parse(event.date) <= Date.now()) {
        fail(400, 'Pendaftaran event ini sudah ditutup.');
      }
      const category = event.categories.find((item) => item.id === categoryId);
      if (!category) fail(404, 'Kategori event tidak ditemukan.');
      if (category.registered >= category.quota) {
        fail(409, `Kuota kategori ${category.name} sudah penuh.`);
      }
      const duplicate = db
        .prepare('SELECT 1 FROM registrations WHERE event_id = ? AND runner_email = ?')
        .get(eventId, email);
      if (duplicate) fail(409, 'Kamu sudah terdaftar di event ini.');

      const amount = Math.min(...event.categories.map((item) => item.price));
      const bib = String(2001 + db.prepare('SELECT COUNT(*) AS count FROM registrations').get().count);
      const id = randomUUID();
      const createdAt = new Date().toISOString();
      const code = `KALCER|${eventId}|${bib}|${email}`;
      db.prepare(`
        INSERT INTO registrations (
          id, event_id, category_id, event_name, event_date, venue, city,
          category_name, bib, runner_name, runner_email, jersey_size, amount,
          payment_method, code, created_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `).run(
        id,
        eventId,
        categoryId,
        event.name,
        event.date,
        event.venue,
        event.city,
        category.name,
        bib,
        runnerName,
        email,
        jerseySize,
        amount,
        paymentMethod,
        code,
        createdAt,
      );
      db.prepare('UPDATE categories SET registered = registered + 1 WHERE id = ?')
        .run(categoryId);
      return {
        id,
        eventId,
        eventName: event.name,
        eventDate: event.date,
        venue: event.venue,
        city: event.city,
        categoryName: category.name,
        bib,
        runnerName,
        runnerEmail: email,
        jerseySize,
        amount,
        paymentMethod,
        code,
        createdAt,
      };
    });

    res.status(201).json({ data: registration });
  });

  app.get('/v1/registrations/me', (req, res) => {
    const email = requiredEmail(req);
    const rows = db.prepare(`
      SELECT * FROM registrations WHERE runner_email = ? ORDER BY created_at DESC
    `).all(email);
    res.json({ data: rows.map(registrationJson) });
  });

  app.get('/v1/photos', (req, res) => {
    const email = requiredEmail(req);
    const eventId = requiredText(String(req.query.eventId ?? ''), 'Event');
    const bib = String(req.query.bib ?? '').trim();
    const spot = String(req.query.spot ?? '').trim();
    const rows = db.prepare(`
      SELECT * FROM photos
      WHERE event_id = ? AND hidden = 0 AND available = 1
      ORDER BY taken_at
    `).all(eventId);
    const results = rows
      .filter((row) => {
        const bibs = parseJsonList(row.bibs);
        return (!bib || bibs.includes(bib)) && (!spot || row.spot === spot);
      })
      .map((row) => {
        const purchased = db.prepare(`
          SELECT 1 FROM order_items oi
          JOIN orders o ON o.id = oi.order_id
          WHERE oi.photo_id = ? AND o.user_email = ?
        `).get(row.id, email);
        return photoJson(row, Boolean(purchased));
      });
    res.json({ data: results });
  });

  app.post('/v1/orders', (req, res) => {
    const email = requiredEmail(req);
    const body = req.body ?? {};
    if (
      !Array.isArray(body.photoIds) ||
      body.photoIds.length === 0 ||
      body.photoIds.length > 50
    ) {
      fail(400, 'Pilih minimal satu foto.');
    }
    const photoIds = [...new Set(body.photoIds.map((id) => requiredText(id, 'Foto')))];
    if (photoIds.length !== body.photoIds.length) {
      fail(400, 'Daftar foto berisi ID duplikat.');
    }
    const paymentMethod = requiredText(body.paymentMethod, 'Metode pembayaran', 50);

    const order = inTransaction(db, () => {
      const photos = photoIds.map((id) => {
        const photo = db.prepare('SELECT * FROM photos WHERE id = ?').get(id);
        if (!photo || photo.hidden || !photo.available) {
          fail(409, 'Salah satu foto sudah tidak tersedia.');
        }
        const owned = db.prepare(`
          SELECT 1 FROM order_items oi
          JOIN orders o ON o.id = oi.order_id
          WHERE oi.photo_id = ? AND o.user_email = ?
        `).get(id, email);
        if (owned) fail(409, 'Kamu sudah memiliki salah satu foto ini.');
        return photo;
      });
      const total = photos.reduce((sum, photo) => sum + photo.price, 0);
      const id = randomUUID();
      const createdAt = new Date().toISOString();
      db.prepare(`
        INSERT INTO orders (id, user_email, total, photo_count, payment_method, created_at)
        VALUES (?, ?, ?, ?, ?, ?)
      `).run(id, email, total, photos.length, paymentMethod, createdAt);
      const insertOrderItem = db.prepare(
        'INSERT INTO order_items (order_id, photo_id) VALUES (?, ?)',
      );
      const markPhotoSold = db.prepare(`
        UPDATE photos SET sold_count = sold_count + 1, available = 0 WHERE id = ?
      `);
      photos.forEach((photo) => {
        insertOrderItem.run(id, photo.id);
        markPhotoSold.run(photo.id);
      });
      return { id, total, photoCount: photos.length, paymentMethod, createdAt };
    });

    res.status(201).json({ data: order });
  });

  app.get('/v1/orders/me/photos', (req, res) => {
    const email = requiredEmail(req);
    const rows = db.prepare(`
      SELECT p.* FROM photos p
      JOIN order_items oi ON oi.photo_id = p.id
      JOIN orders o ON o.id = oi.order_id
      WHERE o.user_email = ?
      ORDER BY o.created_at DESC
    `).all(email);
    res.json({ data: rows.map((row) => photoJson(row, true)) });
  });

  app.post('/v1/photos/:id/report', (req, res) => {
    const email = requiredEmail(req);
    const photoId = requiredText(req.params.id, 'Foto');
    const reason = requiredText(req.body?.reason, 'Alasan laporan', 160);
    if (!reportReasons.has(reason)) fail(400, 'Alasan laporan tidak dikenal.');
    const photo = db.prepare('SELECT id FROM photos WHERE id = ?').get(photoId);
    if (!photo) fail(404, 'Foto tidak ditemukan.');
    db.prepare(`
      INSERT INTO photo_reports (id, photo_id, reporter_email, reason, created_at)
      VALUES (?, ?, ?, ?, ?)
    `).run(randomUUID(), photoId, email, reason, new Date().toISOString());
    if (reason === 'Saya ada di foto ini dan ingin foto disembunyikan') {
      db.prepare('UPDATE photos SET hidden = 1 WHERE id = ?').run(photoId);
    }
    res.status(201).json({ data: { message: 'Laporan foto berhasil diterima.' } });
  });

  app.post(
    '/v1/photos',
    (req, _res, next) => {
      try {
        req.userEmail = requiredEmail(req);
        next();
      } catch (error) {
        next(error);
      }
    },
    upload.single('file'),
    async (req, res, next) => {
      try {
        const eventId = requiredText(req.body.eventId, 'Event');
        const spot = requiredText(req.body.spot, 'Titik foto');
        const photographerName = requiredText(
          req.body.photographerName,
          'Nama fotografer',
        );
        const price = integerNumber(req.body.price, 'Harga foto', {
          minimum: 5000,
          maximum: 100000,
        });
        const bibs = String(req.body.bibs ?? '')
          .split(',')
          .map((bib) => bib.trim())
          .filter(Boolean);
        if (!bibs.length) fail(400, 'Minimal satu nomor BIB wajib diisi.');
        if (bibs.length > 50) fail(400, 'Maksimal 50 nomor BIB per foto.');
        if (!req.file) fail(400, 'File foto wajib diunggah.');

        const event = findEvent(db, eventId);
        if (!event) fail(404, 'Event tidak ditemukan.');
        if (event.photoSpots.length && !event.photoSpots.includes(spot)) {
          fail(400, 'Titik foto tidak terdaftar pada event ini.');
        }
        const id = randomUUID();
        const imageUrl = `${req.protocol}://${req.get('host')}/uploads/${req.file.filename}`;
        const takenAt = new Date().toISOString();
        db.prepare(`
          INSERT INTO photos (
            id, event_id, event_name, spot, photographer_email,
            photographer_name, image_url, bibs, price, taken_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        `).run(
          id,
          eventId,
          event.name,
          spot,
          req.userEmail,
          photographerName,
          imageUrl,
          JSON.stringify(bibs),
          price,
          takenAt,
        );
        res.status(201).json({
          data: photoJson(db.prepare('SELECT * FROM photos WHERE id = ?').get(id)),
        });
      } catch (error) {
        if (req.file) {
          try {
            await unlink(req.file.path);
          } catch (cleanupError) {
            console.error('Could not remove rejected photo upload:', cleanupError);
          }
        }
        next(error);
      }
    },
  );

  app.get('/v1/photographers/me/photos', (req, res) => {
    const email = requiredEmail(req);
    const rows = db.prepare(`
      SELECT * FROM photos
      WHERE photographer_email = ? AND available = 1
      ORDER BY taken_at DESC
    `).all(email);
    res.json({ data: rows.map((row) => photoJson(row)) });
  });

  app.get('/v1/photographers/me/stats', (req, res) => {
    const email = requiredEmail(req);
    const stats = db.prepare(`
      SELECT
        COUNT(*) AS totalPhotos,
        COALESCE(SUM(sold_count), 0) AS totalSold,
        COALESCE(SUM(sold_count * price), 0) AS grossRevenue
      FROM photos WHERE photographer_email = ?
    `).get(email);
    res.json({
      data: {
        totalPhotos: stats.totalPhotos,
        totalSold: stats.totalSold,
        grossRevenue: stats.grossRevenue,
        netRevenue: Math.floor(
          (stats.grossRevenue * (100 - platformFeePercent)) / 100,
        ),
      },
    });
  });

  app.use('/v1', (_req, _res, next) => next(new ApiError(404, 'Endpoint tidak ditemukan.')));
  app.use((error, _req, res, _next) => {
    if (res.headersSent) return;
    if (error instanceof multer.MulterError) {
      const status = error.code === 'LIMIT_FILE_SIZE' ? 413 : 400;
      res.status(status).json({
        message:
          error.code === 'LIMIT_FILE_SIZE'
            ? 'Ukuran foto maksimal 10 MB.'
            : 'Unggahan foto tidak valid.',
      });
      return;
    }
    const status =
      error instanceof ApiError
        ? error.status
        : Number.isInteger(error.status) && error.status >= 400 && error.status < 600
          ? error.status
          : 500;
    if (status >= 500) console.error(error);
    res.status(status).json({
      message:
        error instanceof ApiError
          ? error.message
          : status === 400
            ? 'Request tidak valid.'
            : status === 404
              ? 'Resource tidak ditemukan.'
              : status === 413
                ? 'Ukuran request terlalu besar.'
                : 'Terjadi kesalahan pada server.',
    });
  });

  return app;
}
