import mysql from 'mysql2/promise';

const schema = [
  `CREATE TABLE IF NOT EXISTS events (
    id VARCHAR(191) PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    image_url TEXT NOT NULL,
    date VARCHAR(40) NOT NULL,
    city VARCHAR(200) NOT NULL,
    venue VARCHAR(255) NOT NULL,
    organizer VARCHAR(255) NOT NULL,
    route_info TEXT NOT NULL,
    facilities JSON NOT NULL,
    photo_spots JSON NOT NULL,
    created_by VARCHAR(254) NOT NULL
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

  `CREATE TABLE IF NOT EXISTS categories (
    id VARCHAR(191) PRIMARY KEY,
    event_id VARCHAR(191) NOT NULL,
    name VARCHAR(200) NOT NULL,
    distance_km DOUBLE NOT NULL,
    price INTEGER NOT NULL,
    quota INTEGER NOT NULL,
    registered INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT fk_categories_event FOREIGN KEY (event_id)
      REFERENCES events(id) ON DELETE CASCADE
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

  `CREATE TABLE IF NOT EXISTS registrations (
    id VARCHAR(191) PRIMARY KEY,
    event_id VARCHAR(191) NOT NULL,
    category_id VARCHAR(191) NOT NULL,
    event_name VARCHAR(255) NOT NULL,
    event_date VARCHAR(40) NOT NULL,
    venue VARCHAR(255) NOT NULL,
    city VARCHAR(200) NOT NULL,
    category_name VARCHAR(200) NOT NULL,
    bib VARCHAR(32) NOT NULL UNIQUE,
    runner_name VARCHAR(200) NOT NULL,
    runner_email VARCHAR(254) NOT NULL,
    jersey_size VARCHAR(20) NOT NULL,
    amount INTEGER NOT NULL,
    payment_method VARCHAR(50) NOT NULL,
    code VARCHAR(512) NOT NULL,
    created_at VARCHAR(40) NOT NULL,
    UNIQUE KEY uq_registration_event_runner (event_id, runner_email),
    CONSTRAINT fk_registrations_event FOREIGN KEY (event_id)
      REFERENCES events(id),
    CONSTRAINT fk_registrations_category FOREIGN KEY (category_id)
      REFERENCES categories(id)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

  `CREATE TABLE IF NOT EXISTS photos (
    id VARCHAR(191) PRIMARY KEY,
    event_id VARCHAR(191) NOT NULL,
    event_name VARCHAR(255) NOT NULL,
    spot VARCHAR(200) NOT NULL,
    photographer_email VARCHAR(254) NOT NULL,
    photographer_name VARCHAR(200) NOT NULL,
    image_url TEXT NOT NULL,
    bibs JSON NOT NULL,
    price INTEGER NOT NULL,
    taken_at VARCHAR(40) NOT NULL,
    sold_count INTEGER NOT NULL DEFAULT 0,
    hidden INTEGER NOT NULL DEFAULT 0,
    available INTEGER NOT NULL DEFAULT 1,
    CONSTRAINT fk_photos_event FOREIGN KEY (event_id) REFERENCES events(id)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

  `CREATE TABLE IF NOT EXISTS orders (
    id VARCHAR(191) PRIMARY KEY,
    user_email VARCHAR(254) NOT NULL,
    total INTEGER NOT NULL,
    photo_count INTEGER NOT NULL,
    payment_method VARCHAR(50) NOT NULL,
    created_at VARCHAR(40) NOT NULL
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

  `CREATE TABLE IF NOT EXISTS order_items (
    order_id VARCHAR(191) NOT NULL,
    photo_id VARCHAR(191) NOT NULL,
    PRIMARY KEY(order_id, photo_id),
    CONSTRAINT fk_order_items_order FOREIGN KEY (order_id)
      REFERENCES orders(id) ON DELETE CASCADE,
    CONSTRAINT fk_order_items_photo FOREIGN KEY (photo_id)
      REFERENCES photos(id)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

  `CREATE TABLE IF NOT EXISTS photo_reports (
    id VARCHAR(191) PRIMARY KEY,
    photo_id VARCHAR(191) NOT NULL,
    reporter_email VARCHAR(254) NOT NULL,
    reason VARCHAR(160) NOT NULL,
    created_at VARCHAR(40) NOT NULL,
    CONSTRAINT fk_photo_reports_photo FOREIGN KEY (photo_id)
      REFERENCES photos(id)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

  `CREATE TABLE IF NOT EXISTS bib_numbers (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY
  ) ENGINE=InnoDB`,
];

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

export async function createDatabase({
  connectionString = process.env.MYSQL_URL,
  pool,
} = {}) {
  if (!pool && !connectionString) {
    throw new Error('MYSQL_URL must be set to connect to MySQL.');
  }
  const database = pool ?? mysql.createPool(connectionString);
  const query = async (executor, sql, params = []) => {
    const [result] = await executor.query(sql, params);
    return {
      rows: Array.isArray(result) ? result : [],
      insertId: result.insertId ?? null,
    };
  };

  try {
    for (const statement of schema) await database.query(statement);
    const { rows } = await query(database, 'SELECT COUNT(*) AS count FROM events');
    if (Number(rows[0].count) === 0) {
      await seedDatabase({
        query: (sql, params) => query(database, sql, params),
        transaction: (action) =>
          runTransaction(database, query, action),
      });
    }
  } catch (error) {
    await database.end();
    throw error;
  }

  return {
    query: (sql, params) => query(database, sql, params),
    transaction: (action) => runTransaction(database, query, action),
    close: () => database.end(),
  };
}

async function runTransaction(database, query, action) {
  const connection = await database.getConnection();
  const client = {
    query: (sql, params) => query(connection, sql, params),
  };
  try {
    await connection.beginTransaction();
    const result = await action(client);
    await connection.commit();
    return result;
  } catch (error) {
    try {
      await connection.rollback();
    } catch (rollbackError) {
      error.rollbackError = rollbackError;
    }
    throw error;
  } finally {
    connection.release();
  }
}

async function seedDatabase(db) {
  await db.transaction(async (client) => {
    for (const event of seedEvents) {
      const date = new Date(Date.now() + event.daysFromNow * 86400000).toISOString();
      await client.query(`
        INSERT INTO events (
          id, name, description, image_url, date, city, venue, organizer,
          route_info, facilities, photo_spots, created_by
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `, [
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
      ]);
      for (const [index, category] of event.categories.entries()) {
        await client.query(`
          INSERT INTO categories (
            id, event_id, name, distance_km, price, quota
          ) VALUES (?, ?, ?, ?, ?, ?)
        `, [
          `${event.id}-category-${index + 1}`,
          event.id,
          category.name,
          category.distanceKm,
          category.price,
          category.quota,
        ]);
      }
    }
  });
}
