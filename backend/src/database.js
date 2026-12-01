import { mkdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { DatabaseSync } from 'node:sqlite';

const schema = `
  PRAGMA foreign_keys = ON;

  CREATE TABLE IF NOT EXISTS events (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    image_url TEXT NOT NULL DEFAULT '',
    date TEXT NOT NULL,
    city TEXT NOT NULL,
    venue TEXT NOT NULL,
    organizer TEXT NOT NULL,
    route_info TEXT NOT NULL DEFAULT '',
    facilities TEXT NOT NULL DEFAULT '[]',
    photo_spots TEXT NOT NULL DEFAULT '[]',
    created_by TEXT NOT NULL
  );

  CREATE TABLE IF NOT EXISTS categories (
    id TEXT PRIMARY KEY,
    event_id TEXT NOT NULL REFERENCES events(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    distance_km REAL NOT NULL,
    price INTEGER NOT NULL,
    quota INTEGER NOT NULL,
    registered INTEGER NOT NULL DEFAULT 0
  );

  CREATE TABLE IF NOT EXISTS registrations (
    id TEXT PRIMARY KEY,
    event_id TEXT NOT NULL REFERENCES events(id),
    category_id TEXT NOT NULL REFERENCES categories(id),
    event_name TEXT NOT NULL,
    event_date TEXT NOT NULL,
    venue TEXT NOT NULL,
    city TEXT NOT NULL,
    category_name TEXT NOT NULL,
    bib TEXT NOT NULL UNIQUE,
    runner_name TEXT NOT NULL,
    runner_email TEXT NOT NULL,
    jersey_size TEXT NOT NULL,
    amount INTEGER NOT NULL,
    payment_method TEXT NOT NULL,
    code TEXT NOT NULL,
    created_at TEXT NOT NULL,
    UNIQUE(event_id, runner_email)
  );

  CREATE TABLE IF NOT EXISTS photos (
    id TEXT PRIMARY KEY,
    event_id TEXT NOT NULL REFERENCES events(id),
    event_name TEXT NOT NULL,
    spot TEXT NOT NULL,
    photographer_email TEXT NOT NULL,
    photographer_name TEXT NOT NULL,
    image_url TEXT NOT NULL,
    bibs TEXT NOT NULL DEFAULT '[]',
    price INTEGER NOT NULL,
    taken_at TEXT NOT NULL,
    sold_count INTEGER NOT NULL DEFAULT 0,
    hidden INTEGER NOT NULL DEFAULT 0,
    available INTEGER NOT NULL DEFAULT 1
  );

  CREATE TABLE IF NOT EXISTS orders (
    id TEXT PRIMARY KEY,
    user_email TEXT NOT NULL,
    total INTEGER NOT NULL,
    photo_count INTEGER NOT NULL,
    payment_method TEXT NOT NULL,
    created_at TEXT NOT NULL
  );

  CREATE TABLE IF NOT EXISTS order_items (
    order_id TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    photo_id TEXT NOT NULL REFERENCES photos(id),
    PRIMARY KEY(order_id, photo_id)
  );

  CREATE TABLE IF NOT EXISTS photo_reports (
    id TEXT PRIMARY KEY,
    photo_id TEXT NOT NULL REFERENCES photos(id),
    reporter_email TEXT NOT NULL,
    reason TEXT NOT NULL,
    created_at TEXT NOT NULL
  );
`;

const seedEvents = [
  {
    id: 'event-surabaya-sunrise',
    name: 'Surabaya Sunrise Fun Run',
    description: 'Lari santai menyambut matahari terbit di Kota Pahlawan.',
    imageUrl:
      'https://images.unsplash.com/photo-1552674605-db6ffd4facb5?w=900&h=600&fit=crop',
    daysFromNow: 14,
    city: 'Surabaya',
    venue: 'Taman Bungkul',
    organizer: 'Pelari Kalcer Run Community',
    routeInfo: 'Start Taman Bungkul - Jalan Raya Darmo - Finish Taman Bungkul',
    facilities: ['Jersey', 'Medali finisher', 'Water station', 'Nomor BIB'],
    photoSpots: ['Start', 'KM 1', 'Finish Line'],
    categories: [
      { name: '3K Fun Run', distanceKm: 3, price: 95000, quota: 500 },
      { name: '5K Fun Run', distanceKm: 5, price: 125000, quota: 800 },
      { name: '10K Race', distanceKm: 10, price: 175000, quota: 400 },
    ],
  },
  {
    id: 'event-jakarta-night',
    name: 'Jakarta Night Run',
    description: 'Nikmati suasana malam Jakarta sambil berlari bersama.',
    imageUrl:
      'https://images.unsplash.com/photo-1530549387789-4c1017266635?w=900&h=600&fit=crop',
    daysFromNow: 28,
    city: 'Jakarta',
    venue: 'Gelora Bung Karno',
    organizer: 'Jakarta Runners',
    routeInfo: 'Start dan finish di Plaza Barat GBK.',
    facilities: ['Nomor BIB', 'Water station', 'Foto dokumentasi'],
    photoSpots: ['Start', 'Bundaran HI', 'Finish'],
    categories: [
      { name: '5K Fun Run', distanceKm: 5, price: 110000, quota: 1000 },
      { name: '10K Race', distanceKm: 10, price: 160000, quota: 600 },
    ],
  },
];

export function createDatabase(filename = './data/pelari-kalcer.sqlite') {
  const resolvedPath = filename === ':memory:' ? filename : resolve(filename);
  if (resolvedPath !== ':memory:') mkdirSync(dirname(resolvedPath), { recursive: true });

  const db = new DatabaseSync(resolvedPath);
  db.exec(schema);

  const eventCount = db.prepare('SELECT COUNT(*) AS count FROM events').get().count;
  if (eventCount === 0) seedDatabase(db);

  return db;
}

function seedDatabase(db) {
  const insertEvent = db.prepare(`
    INSERT INTO events (
      id, name, description, image_url, date, city, venue, organizer,
      route_info, facilities, photo_spots, created_by
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `);
  const insertCategory = db.prepare(`
    INSERT INTO categories (
      id, event_id, name, distance_km, price, quota
    ) VALUES (?, ?, ?, ?, ?, ?)
  `);

  for (const event of seedEvents) {
    const date = new Date(Date.now() + event.daysFromNow * 86400000).toISOString();
    insertEvent.run(
      event.id,
      event.name,
      event.description,
      event.imageUrl,
      date,
      event.city,
      event.venue,
      event.organizer,
      event.routeInfo,
      JSON.stringify(event.facilities),
      JSON.stringify(event.photoSpots),
      'seed',
    );
    event.categories.forEach((category, index) => {
      insertCategory.run(
        `${event.id}-category-${index + 1}`,
        event.id,
        category.name,
        category.distanceKm,
        category.price,
        category.quota,
      );
    });
  }
}
