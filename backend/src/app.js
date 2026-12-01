import { randomUUID } from 'node:crypto';
import { mkdir, unlink } from 'node:fs/promises';
import { extname, resolve } from 'node:path';
import express from 'express';
import multer from 'multer';
import {
  createAccessToken,
  hashPassword,
  verifyAccessToken,
  verifyPassword,
} from './auth.js';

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
  if (!req.auth?.email) fail(401, 'Silakan masuk untuk melanjutkan.');
  return req.auth.email;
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

function routePointsFromInfo(routeInfo) {
  const separators = /\s*(?:→|->|➜|⇒)\s*|\s+[-–—]\s+/u;
  if (!separators.test(routeInfo)) return [];

  return [...new Set(
    routeInfo
      .split(separators)
      .map((segment) => segment.trim().replace(/^[,.;:]+|[,.;:]+$/gu, '').trim())
      .filter(Boolean),
  )];
}

function eventInput(body) {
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
    id: category.id == null || category.id === ''
      ? null
      : requiredText(category.id, 'ID kategori', 191),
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
  const categoryIds = categories.flatMap((category) =>
    category.id == null ? [] : [category.id],
  );
  if (new Set(categoryIds).size !== categoryIds.length) {
    fail(400, 'ID kategori tidak boleh duplikat.');
  }

  const routeInfo = String(body.routeInfo ?? '');
  const routePoints = routePointsFromInfo(routeInfo);

  return {
    name,
    description: String(body.description ?? ''),
    imageUrl: String(body.imageUrl ?? ''),
    date: date.toISOString(),
    city,
    venue,
    organizer,
    routeInfo,
    facilities: stringList(body.facilities ?? [], 'Fasilitas'),
    photoSpots: routePoints.length
      ? routePoints
      : stringList(body.photoSpots ?? [], 'Titik foto'),
    categories,
  };
}

function parseJsonList(value) {
  if (Array.isArray(value)) return value;
  return JSON.parse(value || '[]');
}

async function eventJson(db, row) {
  const { rows: categories } = await db.query(`
      SELECT id, name, distance_km AS "distanceKm", price, quota, registered
      FROM categories WHERE event_id = ? ORDER BY distance_km
    `, [row.id]);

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

async function findEvent(db, id) {
  const { rows } = await db.query('SELECT * FROM events WHERE id = ?', [id]);
  return rows[0] ? eventJson(db, rows[0]) : null;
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

function publicUser(row) {
  return {
    id: row.id,
    name: row.full_name,
    email: row.email,
    role: row.role,
    createdAt: row.created_at,
  };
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
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');
    if (req.method === 'OPTIONS') return res.sendStatus(204);
    next();
  });
}

export async function createApp({
  db,
  uploadDir = './uploads',
  platformFeePercent = 10,
  corsOrigin = '*',
  authTokenSecret = process.env.AUTH_TOKEN_SECRET,
} = {}) {
  if (!db) throw new Error('createApp requires an initialized PostgreSQL database.');
  if (
    typeof authTokenSecret !== 'string' ||
    Buffer.byteLength(authTokenSecret, 'utf8') < 32
  ) {
    throw new Error('AUTH_TOKEN_SECRET must contain at least 32 bytes.');
  }
  const uploads = resolve(uploadDir);
  await mkdir(uploads, { recursive: true });

  const app = express();
  configureCors(app, corsOrigin);
  app.use(express.json({ limit: '1mb' }));
  app.use('/uploads', express.static(uploads, { fallthrough: false }));
  app.get('/health', (_req, res) => res.json({ status: 'ok' }));
  app.use('/v1', (req, res, next) => {
    const publicRoute =
      (req.method === 'POST' &&
        ['/auth/register', '/auth/login'].includes(req.path)) ||
      (req.method === 'GET' && req.path === '/events');
    if (publicRoute) return next();

    const authorization = req.get('Authorization') ?? '';
    const match = /^Bearer ([^\s]+)$/i.exec(authorization);
    const user = match
      ? verifyAccessToken(match[1], authTokenSecret)
      : null;
    if (!user) {
      res.status(401).json({
        message: 'Sesi tidak valid atau sudah berakhir. Silakan masuk kembali.',
      });
      return;
    }
    req.auth = user;
    next();
  });

  app.post('/v1/auth/register', async (req, res) => {
    const body = req.body ?? {};
    const fullName = requiredText(body.name, 'Nama', 200);
    const email = requiredText(body.email, 'Email', 254).toLowerCase();
    const password = body.password;
    const role = requiredText(body.role ?? 'runner', 'Peran', 30);
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      fail(400, 'Format email tidak valid.');
    }
    if (typeof password !== 'string' || password.length < 6 || password.length > 128) {
      fail(400, 'Kata sandi harus terdiri dari 6 sampai 128 karakter.');
    }
    if (!['runner', 'organizer', 'photographer'].includes(role)) {
      fail(400, 'Peran akun tidak valid.');
    }

    const passwordHash = await hashPassword(password);
    const { rows } = await db.query(`
      INSERT INTO users (id, full_name, email, password_hash, role)
      VALUES (?, ?, ?, ?, ?)
      RETURNING id, full_name, email, role, created_at
    `, [randomUUID(), fullName, email, passwordHash, role]);
    res.status(201).json({ data: publicUser(rows[0]) });
  });

  app.post('/v1/auth/login', async (req, res) => {
    const body = req.body ?? {};
    const email = typeof body.email === 'string'
      ? body.email.trim().toLowerCase()
      : '';
    const password = body.password;
    if (
      !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) ||
      typeof password !== 'string'
    ) {
      fail(400, 'Email atau kata sandi tidak valid.');
    }

    const { rows } = await db.query(
      'SELECT * FROM users WHERE LOWER(email) = ?',
      [email],
    );
    const user = rows[0];
    if (!user || !(await verifyPassword(password, user.password_hash))) {
      fail(401, 'Email atau kata sandi salah.');
    }
    res.json({
      data: {
        user: publicUser(user),
        token: createAccessToken(user, authTokenSecret),
      },
    });
  });

  app.put('/v1/auth/me', async (req, res) => {
    const fullName = requiredText(req.body?.name, 'Nama', 200);
    const { rows } = await db.query(`
      UPDATE users SET full_name = ?
      WHERE id = ?
      RETURNING id, full_name, email, role, created_at
    `, [fullName, req.auth.sub]);
    if (!rows[0]) fail(401, 'Akun tidak ditemukan. Silakan masuk kembali.');
    res.json({ data: publicUser(rows[0]) });
  });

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

  app.get('/v1/events/organizer/me', async (req, res) => {
    const organizerEmail = requiredEmail(req);
    const { rows } = await db.query(
      'SELECT * FROM events WHERE created_by = ?',
      [organizerEmail],
    );
    const events = await Promise.all(rows.map((row) => eventJson(db, row)));
    res.json({ data: events });
  });

  app.get('/v1/events', async (req, res) => {
    const query = String(req.query.q ?? '').trim().toLowerCase();
    const distance = req.query.distance == null
      ? null
      : nonNegativeNumber(req.query.distance, 'Jarak', { minimum: 1, maximum: 100 });

    const { rows } = await db.query('SELECT * FROM events');
    const events = (await Promise.all(rows.map((row) => eventJson(db, row))))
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

  app.post('/v1/events', async (req, res) => {
    const organizerEmail = requiredEmail(req);
    const event = eventInput(req.body ?? {});
    const id = randomUUID();

    await db.transaction(async (client) => {
      await client.query(`
        INSERT INTO events (
          id, name, description, image_url, date, city, venue, organizer,
          route_info, facilities, photo_spots, created_by
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `, [
        id,
        event.name,
        event.description,
        event.imageUrl,
        event.date,
        event.city,
        event.venue,
        event.organizer,
        event.routeInfo,
        JSON.stringify(event.facilities),
        JSON.stringify(event.photoSpots),
        organizerEmail,
      ]);
      for (const category of event.categories) {
        await client.query(`
          INSERT INTO categories (id, event_id, name, distance_km, price, quota)
          VALUES (?, ?, ?, ?, ?, ?)
        `, [
          randomUUID(),
          id,
          category.name,
          category.distanceKm,
          category.price,
          category.quota,
        ]);
      }
    });

    res.status(201).json({ data: await findEvent(db, id) });
  });

  app.put('/v1/events/:id', async (req, res) => {
    const organizerEmail = requiredEmail(req);
    const event = eventInput(req.body ?? {});
    const eventId = requiredText(req.params.id, 'ID event', 191);

    await db.transaction(async (client) => {
      const { rows: owners } = await client.query(`
        SELECT id FROM events
        WHERE id = ? AND created_by = ?
        FOR UPDATE
      `, [eventId, organizerEmail]);
      if (owners.length === 0) fail(404, 'Event tidak ditemukan.');

      const { rows: existingCategories } = await client.query(`
        SELECT id, registered FROM categories
        WHERE event_id = ?
        FOR UPDATE
      `, [eventId]);
      const existingById = new Map(
        existingCategories.map((category) => [category.id, category]),
      );
      const submittedIds = new Set(
        event.categories.flatMap((category) =>
          category.id == null ? [] : [category.id],
        ),
      );
      for (const submittedId of submittedIds) {
        if (!existingById.has(submittedId)) {
          fail(400, 'Kategori event tidak valid.');
        }
      }

      for (const category of event.categories) {
        const existing = category.id == null
          ? null
          : existingById.get(category.id);
        if (existing && category.quota < Number(existing.registered)) {
          fail(409, 'Kuota kategori tidak boleh kurang dari jumlah peserta terdaftar.');
        }
        if (existing) {
          await client.query(`
            UPDATE categories
            SET name = ?, distance_km = ?, price = ?, quota = ?
            WHERE id = ? AND event_id = ?
          `, [
            category.name,
            category.distanceKm,
            category.price,
            category.quota,
            category.id,
            eventId,
          ]);
        } else {
          await client.query(`
            INSERT INTO categories (id, event_id, name, distance_km, price, quota)
            VALUES (?, ?, ?, ?, ?, ?)
          `, [
            randomUUID(),
            eventId,
            category.name,
            category.distanceKm,
            category.price,
            category.quota,
          ]);
        }
      }

      for (const existing of existingCategories) {
        if (submittedIds.has(existing.id)) continue;
        if (Number(existing.registered) > 0) {
          fail(409, 'Kategori dengan peserta terdaftar tidak dapat dihapus.');
        }
        await client.query('DELETE FROM categories WHERE id = ?', [existing.id]);
      }

      await client.query(`
        UPDATE events
        SET name = ?, description = ?, image_url = ?, date = ?, city = ?,
            venue = ?, organizer = ?, route_info = ?, facilities = ?,
            photo_spots = ?
        WHERE id = ? AND created_by = ?
      `, [
        event.name,
        event.description,
        event.imageUrl,
        event.date,
        event.city,
        event.venue,
        event.organizer,
        event.routeInfo,
        JSON.stringify(event.facilities),
        JSON.stringify(event.photoSpots),
        eventId,
        organizerEmail,
      ]);
      await client.query(`
        UPDATE registrations
        SET event_name = ?, event_date = ?, venue = ?, city = ?
        WHERE event_id = ?
      `, [event.name, event.date, event.venue, event.city, eventId]);
      for (const category of event.categories) {
        if (category.id == null) continue;
        await client.query(`
          UPDATE registrations SET category_name = ?
          WHERE event_id = ? AND category_id = ?
        `, [category.name, eventId, category.id]);
      }
    });

    res.json({ data: await findEvent(db, eventId) });
  });

  app.delete('/v1/events/:id', async (req, res) => {
    const organizerEmail = requiredEmail(req);
    const eventId = requiredText(req.params.id, 'ID event', 191);
    await db.transaction(async (client) => {
      const { rows: owners } = await client.query(`
        SELECT id FROM events
        WHERE id = ? AND created_by = ?
        FOR UPDATE
      `, [eventId, organizerEmail]);
      if (owners.length === 0) fail(404, 'Event tidak ditemukan.');

      const { rows: registrations } = await client.query(
        'SELECT COUNT(*) AS count FROM registrations WHERE event_id = ?',
        [eventId],
      );
      const { rows: photos } = await client.query(
        'SELECT COUNT(*) AS count FROM photos WHERE event_id = ?',
        [eventId],
      );
      if (Number(registrations[0].count) > 0 || Number(photos[0].count) > 0) {
        fail(409, 'Event memiliki peserta atau foto terkait dan tidak dapat dihapus.');
      }
      await client.query('DELETE FROM events WHERE id = ?', [eventId]);
    });
    res.sendStatus(204);
  });

  app.post('/v1/registrations', async (req, res) => {
    const email = requiredEmail(req);
    const body = req.body ?? {};
    const eventId = requiredText(body.eventId, 'Event');
    const categoryId = requiredText(body.categoryId, 'Kategori');
    const runnerName = requiredText(body.runnerName, 'Nama pelari');
    const jerseySize = requiredText(body.jerseySize, 'Ukuran jersey', 20);
    const paymentMethod = requiredText(body.paymentMethod, 'Metode pembayaran', 50);

    const registration = await db.transaction(async (client) => {
      const event = await findEvent(client, eventId);
      if (!event) fail(404, 'Event tidak ditemukan.');
      if (Date.parse(event.date) <= Date.now()) {
        fail(400, 'Pendaftaran event ini sudah ditutup.');
      }
      const { rows: lockedCategories } = await client.query(`
        SELECT id, event_id, name, distance_km AS "distanceKm", price, quota, registered
        FROM categories WHERE id = ? AND event_id = ? FOR UPDATE
      `, [categoryId, eventId]);
      const category = lockedCategories[0];
      if (!category) fail(404, 'Kategori event tidak ditemukan.');
      if (category.registered >= category.quota) {
        fail(409, `Kuota kategori ${category.name} sudah penuh.`);
      }
      const { rows: duplicates } = await client.query(
        'SELECT 1 FROM registrations WHERE event_id = ? AND runner_email = ?',
        [eventId, email],
      );
      if (duplicates[0]) fail(409, 'Kamu sudah terdaftar di event ini.');

      const amount = Math.min(...event.categories.map((item) => item.price));
      const { rows: bibNumbers } = await client.query(
        'INSERT INTO bib_numbers DEFAULT VALUES RETURNING id',
      );
      const bib = String(2000 + Number(bibNumbers[0].id));
      const id = randomUUID();
      const createdAt = new Date().toISOString();
      const code = `KALCER|${eventId}|${bib}|${email}`;
      await client.query(`
        INSERT INTO registrations (
          id, event_id, category_id, event_name, event_date, venue, city,
          category_name, bib, runner_name, runner_email, jersey_size, amount,
          payment_method, code, created_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `, [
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
      ]);
      await client.query(
        'UPDATE categories SET registered = registered + 1 WHERE id = ?',
        [categoryId],
      );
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

  app.get('/v1/registrations/me', async (req, res) => {
    const email = requiredEmail(req);
    const { rows } = await db.query(`
      SELECT * FROM registrations WHERE runner_email = ? ORDER BY created_at DESC
    `, [email]);
    res.json({ data: rows.map(registrationJson) });
  });

  app.get('/v1/photos', async (req, res) => {
    const email = requiredEmail(req);
    const eventId = requiredText(String(req.query.eventId ?? ''), 'Event');
    const bib = String(req.query.bib ?? '').trim();
    const spot = String(req.query.spot ?? '').trim();
    const { rows } = await db.query(`
      SELECT * FROM photos
      WHERE event_id = ? AND hidden = FALSE AND available = TRUE
      ORDER BY taken_at
    `, [eventId]);
    const results = await Promise.all(rows
      .filter((row) => {
        const bibs = parseJsonList(row.bibs);
        return (!bib || bibs.includes(bib)) && (!spot || row.spot === spot);
      })
      .map(async (row) => {
        const { rows: purchases } = await db.query(`
          SELECT 1 FROM order_items oi
          JOIN orders o ON o.id = oi.order_id
          WHERE oi.photo_id = ? AND o.user_email = ?
        `, [row.id, email]);
        return photoJson(row, Boolean(purchases[0]));
      }));
    res.json({ data: results });
  });

  app.post('/v1/orders', async (req, res) => {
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

    const order = await db.transaction(async (client) => {
      const photos = [];
      for (const id of [...photoIds].sort()) {
        const { rows } = await client.query(
          'SELECT * FROM photos WHERE id = ? FOR UPDATE',
          [id],
        );
        const photo = rows[0];
        if (!photo || photo.hidden || !photo.available) {
          fail(409, 'Salah satu foto sudah tidak tersedia.');
        }
        const { rows: purchases } = await client.query(`
          SELECT 1 FROM order_items oi
          JOIN orders o ON o.id = oi.order_id
          WHERE oi.photo_id = ? AND o.user_email = ?
        `, [id, email]);
        if (purchases[0]) fail(409, 'Kamu sudah memiliki salah satu foto ini.');
        photos.push(photo);
      }
      const total = photos.reduce((sum, photo) => sum + photo.price, 0);
      const id = randomUUID();
      const createdAt = new Date().toISOString();
      await client.query(`
        INSERT INTO orders (id, user_email, total, photo_count, payment_method, created_at)
        VALUES (?, ?, ?, ?, ?, ?)
      `, [id, email, total, photos.length, paymentMethod, createdAt]);
      for (const photo of photos) {
        await client.query(
          'INSERT INTO order_items (order_id, photo_id) VALUES (?, ?)',
          [id, photo.id],
        );
        await client.query(
          'UPDATE photos SET sold_count = sold_count + 1, available = FALSE WHERE id = ?',
          [photo.id],
        );
      }
      return { id, total, photoCount: photos.length, paymentMethod, createdAt };
    });

    res.status(201).json({ data: order });
  });

  app.get('/v1/orders/me/photos', async (req, res) => {
    const email = requiredEmail(req);
    const { rows } = await db.query(`
      SELECT p.* FROM photos p
      JOIN order_items oi ON oi.photo_id = p.id
      JOIN orders o ON o.id = oi.order_id
      WHERE o.user_email = ?
      ORDER BY o.created_at DESC
    `, [email]);
    res.json({ data: rows.map((row) => photoJson(row, true)) });
  });

  app.post('/v1/photos/:id/report', async (req, res) => {
    const email = requiredEmail(req);
    const photoId = requiredText(req.params.id, 'Foto');
    const reason = requiredText(req.body?.reason, 'Alasan laporan', 160);
    if (!reportReasons.has(reason)) fail(400, 'Alasan laporan tidak dikenal.');
    await db.transaction(async (client) => {
      const { rows } = await client.query(
        'SELECT id FROM photos WHERE id = ? FOR UPDATE',
        [photoId],
      );
      if (!rows[0]) fail(404, 'Foto tidak ditemukan.');
      await client.query(`
        INSERT INTO photo_reports (id, photo_id, reporter_email, reason, created_at)
        VALUES (?, ?, ?, ?, ?)
      `, [randomUUID(), photoId, email, reason, new Date().toISOString()]);
      if (reason === 'Saya ada di foto ini dan ingin foto disembunyikan') {
        await client.query(
          'UPDATE photos SET hidden = TRUE WHERE id = ?',
          [photoId],
        );
      }
    });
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

        const event = await findEvent(db, eventId);
        if (!event) fail(404, 'Event tidak ditemukan.');
        const allowedSpots = new Set([
          ...event.photoSpots,
          ...routePointsFromInfo(event.routeInfo),
        ]);
        if (allowedSpots.size && !allowedSpots.has(spot)) {
          fail(400, 'Titik foto tidak terdaftar pada event ini.');
        }
        const id = randomUUID();
        const imageUrl = `${req.protocol}://${req.get('host')}/uploads/${req.file.filename}`;
        const takenAt = new Date().toISOString();
        await db.query(`
          INSERT INTO photos (
            id, event_id, event_name, spot, photographer_email,
            photographer_name, image_url, bibs, price, taken_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        `, [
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
        ]);
        const { rows } = await db.query(
          'SELECT * FROM photos WHERE id = ?',
          [id],
        );
        res.status(201).json({
          data: photoJson(rows[0]),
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

  app.get('/v1/photographers/me/photos', async (req, res) => {
    const email = requiredEmail(req);
    const { rows } = await db.query(`
      SELECT * FROM photos
      WHERE photographer_email = ? AND available = TRUE
      ORDER BY taken_at DESC
    `, [email]);
    res.json({ data: rows.map((row) => photoJson(row)) });
  });

  app.get('/v1/photographers/me/stats', async (req, res) => {
    const email = requiredEmail(req);
    const { rows } = await db.query(`
      SELECT
        COUNT(*) AS "totalPhotos",
        COALESCE(SUM(sold_count), 0) AS "totalSold",
        COALESCE(SUM(sold_count * price), 0) AS "grossRevenue"
      FROM photos WHERE photographer_email = ?
    `, [email]);
    const stats = rows[0];
    res.json({
      data: {
        totalPhotos: Number(stats.totalPhotos),
        totalSold: Number(stats.totalSold),
        grossRevenue: Number(stats.grossRevenue),
        netRevenue: Math.floor(
          (Number(stats.grossRevenue) * (100 - platformFeePercent)) / 100,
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
        : isDuplicateKeyError(error)
          ? 409
          : Number.isInteger(error.status) && error.status >= 400 && error.status < 600
            ? error.status
            : 500;
    if (status >= 500) console.error(error);
    res.status(status).json({
      message:
        error instanceof ApiError
          ? error.message
          : isDuplicateKeyError(error)
            ? 'Data yang sama sudah terdaftar.'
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

function isDuplicateKeyError(error) {
  return error.code === '23505' ||
    error.errcode === 2067 ||
    error.errcode === 1555 ||
    error.code === 'ERR_SQLITE_CONSTRAINT_UNIQUE' ||
    error.code === 'ERR_SQLITE_CONSTRAINT_PRIMARYKEY' ||
    error.code === 'SQLITE_CONSTRAINT_UNIQUE' ||
    error.code === 'SQLITE_CONSTRAINT_PRIMARYKEY';
}
