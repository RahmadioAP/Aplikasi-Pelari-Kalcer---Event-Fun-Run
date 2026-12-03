import { DatabaseSync } from 'node:sqlite';

const schema = `
  PRAGMA foreign_keys = ON;
  CREATE TABLE users (
    id TEXT PRIMARY KEY, full_name TEXT NOT NULL, email TEXT NOT NULL,
    password_hash TEXT NOT NULL, role TEXT NOT NULL DEFAULT 'runner',
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
  );
  CREATE UNIQUE INDEX uq_users_email_lower ON users(lower(email));
  CREATE TABLE events (
    id TEXT PRIMARY KEY, name TEXT NOT NULL, description TEXT NOT NULL,
    image_url TEXT NOT NULL, date TEXT NOT NULL, city TEXT NOT NULL,
    venue TEXT NOT NULL, organizer TEXT NOT NULL, route_info TEXT NOT NULL,
    facilities TEXT NOT NULL, photo_spots TEXT NOT NULL, created_by TEXT NOT NULL
  );
  CREATE TABLE categories (
    id TEXT PRIMARY KEY, event_id TEXT NOT NULL REFERENCES events(id) ON DELETE CASCADE,
    name TEXT NOT NULL, distance_km REAL NOT NULL, price INTEGER NOT NULL,
    quota INTEGER NOT NULL, registered INTEGER NOT NULL DEFAULT 0
  );
  CREATE TABLE registrations (
    id TEXT PRIMARY KEY, event_id TEXT NOT NULL REFERENCES events(id),
    category_id TEXT NOT NULL REFERENCES categories(id), event_name TEXT NOT NULL,
    event_date TEXT NOT NULL, venue TEXT NOT NULL, city TEXT NOT NULL,
    category_name TEXT NOT NULL, bib TEXT NOT NULL UNIQUE,
    runner_name TEXT NOT NULL, runner_email TEXT NOT NULL, jersey_size TEXT NOT NULL,
    amount INTEGER NOT NULL, payment_method TEXT NOT NULL, code TEXT NOT NULL,
    created_at TEXT NOT NULL, UNIQUE(event_id, runner_email)
  );
  CREATE TABLE photos (
    id TEXT PRIMARY KEY, event_id TEXT NOT NULL REFERENCES events(id),
    event_name TEXT NOT NULL, spot TEXT NOT NULL, photographer_email TEXT NOT NULL,
    photographer_name TEXT NOT NULL, image_url TEXT NOT NULL, bibs TEXT NOT NULL,
    price INTEGER NOT NULL, taken_at TEXT NOT NULL, sold_count INTEGER NOT NULL DEFAULT 0,
    hidden INTEGER NOT NULL DEFAULT 0, available INTEGER NOT NULL DEFAULT 1
  );
  CREATE TABLE orders (
    id TEXT PRIMARY KEY, user_email TEXT NOT NULL, total INTEGER NOT NULL,
    photo_count INTEGER NOT NULL, payment_method TEXT NOT NULL, created_at TEXT NOT NULL
  );
  CREATE TABLE order_items (
    order_id TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    photo_id TEXT NOT NULL REFERENCES photos(id),
    PRIMARY KEY(order_id, photo_id)
  );
  CREATE TABLE photo_reports (
    id TEXT PRIMARY KEY, photo_id TEXT NOT NULL REFERENCES photos(id),
    reporter_email TEXT NOT NULL, reason TEXT NOT NULL, created_at TEXT NOT NULL
  );
  CREATE TABLE bib_numbers (id INTEGER PRIMARY KEY AUTOINCREMENT);
`;

const events = [
  {
    id: 'event-surabaya-test',
    name: 'Surabaya Test Run',
    city: 'Surabaya',
    venue: 'Taman Bungkul',
    routeInfo: 'Start Taman Bungkul → Jl. Raya Darmo → Finish Taman Bungkul.',
    photoSpots: ['Start'],
    categories: [
      { id: 'surabaya-5k', name: '5K', distance: 5, price: 95000 },
    ],
  },
  {
    id: 'event-jakarta-night',
    name: 'Jakarta Night Run',
    city: 'Jakarta',
    venue: 'Gelora Bung Karno',
    photoSpots: ['Start'],
    categories: [
      { id: 'jakarta-5k', name: '5K', distance: 5, price: 110000 },
    ],
  },
];

export function createSqliteTestDatabase() {
  const database = new DatabaseSync(':memory:');
  database.exec(schema);

  for (const event of events) {
    const date = new Date(Date.now() + 14 * 86400000).toISOString();
    database.prepare(`
      INSERT INTO events (
        id, name, description, image_url, date, city, venue, organizer,
        route_info, facilities, photo_spots, created_by
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    `).run(
      event.id,
      event.name,
      'Event test',
      '',
      date,
      event.city,
      event.venue,
      event.name,
      event.routeInfo ?? '',
      '[]',
      JSON.stringify(event.photoSpots),
      'test',
    );
    for (const category of event.categories) {
      database.prepare(`
        INSERT INTO categories (id, event_id, name, distance_km, price, quota)
        VALUES (?, ?, ?, ?, ?, ?)
      `).run(
        category.id,
        event.id,
        category.name,
        category.distance,
        category.price,
        500,
      );
    }
  }

  const query = async (executor, sql, params = []) => {
    const statement = sql.replace(/\s+FOR UPDATE\s*$/i, '').trim();
    const prepared = executor.prepare(statement);
    if (/^(SELECT|WITH)\b/i.test(statement) || /\bRETURNING\b/i.test(statement)) {
      return { rows: prepared.all(...params) };
    }
    prepared.run(...params);
    return { rows: [] };
  };
  const client = {
    query: (sql, params) => query(database, sql, params),
  };

  return {
    query: (sql, params) => query(database, sql, params),
    transaction: async (action) => {
      database.exec('BEGIN IMMEDIATE');
      try {
        const result = await action(client);
        database.exec('COMMIT');
        return result;
      } catch (error) {
        database.exec('ROLLBACK');
        throw error;
      }
    },
    close: async () => database.close(),
  };
}
