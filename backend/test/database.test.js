import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createSqliteTestDatabase } from '../sqlite-test-database.js';
import { cleanupRemovedSeedEvents } from '../src/database.js';

test('removed seed event cleanup deletes related data and preserves mixed orders', async () => {
  const db = createSqliteTestDatabase();
  try {
    await db.query(`
      INSERT INTO events (
        id, name, description, image_url, date, city, venue, organizer,
        route_info, facilities, photo_spots, created_by
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    `, [
      'e1',
      'Surabaya Sunrise Fun Run',
      'Legacy event',
      '',
      '2026-12-10T05:00:00Z',
      'Surabaya',
      'Taman Bungkul',
      'Pelari Kalcer',
      '',
      '[]',
      '[]',
      'seed',
    ]);
    await db.query(`
      INSERT INTO categories (id, event_id, name, distance_km, price, quota)
      VALUES (?, ?, ?, ?, ?, ?)
    `, ['e1-5k', 'e1', '5K', 5, 45000, 50]);
    await db.query(`
      INSERT INTO registrations (
        id, event_id, category_id, event_name, event_date, venue, city,
        category_name, bib, runner_name, runner_email, jersey_size, amount,
        payment_method, code, created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    `, [
      'registration-e1',
      'e1',
      'e1-5k',
      'Surabaya Sunrise Fun Run',
      '2026-12-10T05:00:00Z',
      'Taman Bungkul',
      'Surabaya',
      '5K',
      'BIB-E1',
      'Runner',
      'runner@example.com',
      'M',
      45000,
      'QRIS',
      'test-code',
      '2026-12-01T00:00:00Z',
    ]);

    const insertPhoto = async (id, eventId, eventName, price) => {
      await db.query(`
        INSERT INTO photos (
          id, event_id, event_name, spot, photographer_email,
          photographer_name, image_url, bibs, price, taken_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `, [
        id,
        eventId,
        eventName,
        'Start',
        'photographer@example.com',
        'Photographer',
        '/photo.jpg',
        '[]',
        price,
        '2026-12-10T05:00:00Z',
      ]);
    };
    await insertPhoto('photo-e1-mixed', 'e1', 'Surabaya Sunrise Fun Run', 45000);
    await insertPhoto('photo-e1-only', 'e1', 'Surabaya Sunrise Fun Run', 25000);
    await insertPhoto(
      'photo-jakarta',
      'event-jakarta-night',
      'Jakarta Night Run',
      45000,
    );
    await db.query(`
      INSERT INTO photo_reports (id, photo_id, reporter_email, reason, created_at)
      VALUES (?, ?, ?, ?, ?)
    `, [
      'report-e1',
      'photo-e1-mixed',
      'reporter@example.com',
      'Other',
      '2026-12-01T00:00:00Z',
    ]);
    await db.query(`
      INSERT INTO orders (id, user_email, total, photo_count, payment_method, created_at)
      VALUES (?, ?, ?, ?, ?, ?), (?, ?, ?, ?, ?, ?)
    `, [
      'order-mixed',
      'buyer@example.com',
      90000,
      2,
      'QRIS',
      '2026-12-01T00:00:00Z',
      'order-e1-only',
      'buyer@example.com',
      25000,
      1,
      'QRIS',
      '2026-12-01T00:00:00Z',
    ]);
    await db.query(`
      INSERT INTO order_items (order_id, photo_id)
      VALUES (?, ?), (?, ?), (?, ?)
    `, [
      'order-mixed',
      'photo-e1-mixed',
      'order-mixed',
      'photo-jakarta',
      'order-e1-only',
      'photo-e1-only',
    ]);

    await cleanupRemovedSeedEvents(db);

    assert.equal(
      (await db.query('SELECT id FROM events WHERE id = ?', ['e1'])).rows.length,
      0,
    );
    assert.equal(
      (await db.query(
        'SELECT id FROM registrations WHERE event_id = ?',
        ['e1'],
      )).rows.length,
      0,
    );
    assert.equal(
      (await db.query('SELECT id FROM photos WHERE event_id = ?', ['e1'])).rows.length,
      0,
    );
    assert.equal(
      (await db.query('SELECT id FROM photo_reports WHERE id = ?', ['report-e1']))
        .rows.length,
      0,
    );
    const orders = (await db.query('SELECT id FROM orders ORDER BY id')).rows;
    assert.equal(orders.length, 1);
    assert.equal(orders[0].id, 'order-mixed');
    const mixedOrder = (await db.query(
      'SELECT total, photo_count FROM orders WHERE id = ?',
      ['order-mixed'],
    )).rows[0];
    assert.equal(mixedOrder.total, 45000);
    assert.equal(mixedOrder.photo_count, 1);
    const remainingItems = (await db.query(
      'SELECT photo_id FROM order_items WHERE order_id = ?',
      ['order-mixed'],
    )).rows;
    assert.equal(remainingItems.length, 1);
    assert.equal(remainingItems[0].photo_id, 'photo-jakarta');
  } finally {
    await db.close();
  }
});
