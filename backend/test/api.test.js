import assert from 'node:assert/strict';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { after, before, test } from 'node:test';
import { createApp } from '../src/app.js';
import { createSqliteTestDatabase } from '../sqlite-test-database.js';

let server;
let db;
let baseUrl;
let temporaryDirectory;
const authTokenSecret = 'test-secret-for-pelari-kalcer-tests-32-bytes';

before(async () => {
  temporaryDirectory = await mkdtemp(join(tmpdir(), 'pelari-kalcer-api-'));
  db = createSqliteTestDatabase();
  const app = await createApp({
    db,
    uploadDir: join(temporaryDirectory, 'uploads'),
    authTokenSecret,
  });
  server = app.listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

async function registerAndLogin(email, role = 'runner') {
  const registration = await fetch(`${baseUrl}/v1/auth/register`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      name: email.split('@')[0],
      email,
      password: 'TestPassword123!',
      role,
    }),
  });
  assert.equal(registration.status, 201);

  const login = await fetch(`${baseUrl}/v1/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: 'TestPassword123!' }),
  });
  assert.equal(login.status, 200);
  const { data } = await login.json();
  return {
    Authorization: `Bearer ${data.token}`,
    'Content-Type': 'application/json',
  };
}

after(async () => {
  if (server) await new Promise((resolve, reject) => server.close((error) => error ? reject(error) : resolve()));
  await db?.close();
  if (temporaryDirectory) {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
});

test('accounts are stored with password hashes and authenticated with bearer tokens', async () => {
  const email = 'auth-test@example.com';
  const registration = await fetch(`${baseUrl}/v1/auth/register`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      name: 'Auth Test',
      email: email.toUpperCase(),
      password: 'TestPassword123!',
      role: 'runner',
    }),
  });
  assert.equal(registration.status, 201);
  const { data: createdUser } = await registration.json();
  assert.equal(createdUser.email, email);
  assert.equal('password_hash' in createdUser, false);

  const { rows } = await db.query(
    'SELECT password_hash FROM users WHERE email = ?',
    [email],
  );
  assert.equal(rows.length, 1);
  assert.notEqual(rows[0].password_hash, 'TestPassword123!');
  assert.match(rows[0].password_hash, /^scrypt\$/);

  const duplicate = await fetch(`${baseUrl}/v1/auth/register`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      name: 'Duplicate User',
      email,
      password: 'TestPassword123!',
      role: 'runner',
    }),
  });
  assert.equal(duplicate.status, 409);

  const invalidLogin = await fetch(`${baseUrl}/v1/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: 'wrong-password' }),
  });
  assert.equal(invalidLogin.status, 401);

  const login = await fetch(`${baseUrl}/v1/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: 'TestPassword123!' }),
  });
  assert.equal(login.status, 200);
  const { data } = await login.json();
  assert.equal(data.user.email, email);
  assert.equal(typeof data.token, 'string');

  const protectedResponse = await fetch(`${baseUrl}/v1/registrations/me`, {
    headers: { Authorization: `Bearer ${data.token}` },
  });
  assert.equal(protectedResponse.status, 200);

  const profileUpdate = await fetch(`${baseUrl}/v1/auth/me`, {
    method: 'PUT',
    headers: {
      Authorization: `Bearer ${data.token}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ name: 'Updated Auth Test' }),
  });
  assert.equal(profileUpdate.status, 200);
  assert.equal((await profileUpdate.json()).data.name, 'Updated Auth Test');

  const tokenParts = data.token.split('.');
  tokenParts[2] =
    `${tokenParts[2][0] === 'a' ? 'b' : 'a'}${tokenParts[2].slice(1)}`;
  const tamperedTokenResponse = await fetch(`${baseUrl}/v1/registrations/me`, {
    headers: { Authorization: `Bearer ${tokenParts.join('.')}` },
  });
  assert.equal(tamperedTokenResponse.status, 401);

  const spoofedIdentity = await fetch(`${baseUrl}/v1/registrations/me`, {
    headers: { 'X-User-Email': email },
  });
  assert.equal(spoofedIdentity.status, 401);
});

test('REST API supports events, registration, and the photographer photo flow', async () => {
  const healthResponse = await fetch(`${baseUrl}/health`);
  assert.deepEqual(await healthResponse.json(), { status: 'ok' });

  const unauthorizedResponse = await fetch(`${baseUrl}/v1/registrations/me`);
  assert.equal(unauthorizedResponse.status, 401);

  const organizerIdentity = await registerAndLogin(
    'organizer@example.com',
    'organizer',
  );
  const identity = await registerAndLogin('runner@example.com');
  const photographerIdentity = await registerAndLogin(
    'photo@example.com',
    'photographer',
  );

  const eventsResponse = await fetch(`${baseUrl}/v1/events`);
  assert.equal(eventsResponse.status, 200);
  const { data: events } = await eventsResponse.json();
  assert.ok(events.length >= 2);

  const createEventResponse = await fetch(`${baseUrl}/v1/events`, {
    method: 'POST',
    headers: organizerIdentity,
    body: JSON.stringify({
      name: 'Bandung Test Run',
      date: new Date(Date.now() + 40 * 86400000).toISOString(),
      city: 'Bandung',
      venue: 'Gasibu',
      organizer: 'Test Organizer',
      routeInfo: 'Start → Jl. Asia Afrika → Finish.',
      categories: [{ name: '5K', distanceKm: 5, price: 100000, quota: 200 }],
      photoSpots: ['Start'],
    }),
  });
  assert.equal(createEventResponse.status, 201);
  const { data: createdEvent } = await createEventResponse.json();
  assert.equal(createdEvent.city, 'Bandung');
  assert.deepEqual(createdEvent.photoSpots, [
    'Start',
    'Jl. Asia Afrika',
    'Finish',
  ]);

  const filteredResponse = await fetch(`${baseUrl}/v1/events?q=surabaya&distance=5`);
  const { data: filteredEvents } = await filteredResponse.json();
  assert.equal(filteredEvents.length, 1);
  assert.equal(filteredEvents[0].city, 'Surabaya');

  const event = events.find((item) => item.city === 'Surabaya');
  const registrationResponse = await fetch(`${baseUrl}/v1/registrations`, {
    method: 'POST',
    headers: { ...identity, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      eventId: event.id,
      categoryId: event.categories[0].id,
      registrationPrice: 1,
      runnerName: 'Test Runner',
      jerseySize: 'M',
      paymentMethod: 'QRIS',
    }),
  });
  assert.equal(registrationResponse.status, 201);
  const { data: registration } = await registrationResponse.json();
  assert.equal(registration.amount, 95000);

  const duplicateResponse = await fetch(`${baseUrl}/v1/registrations`, {
    method: 'POST',
    headers: { ...identity, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      eventId: event.id,
      categoryId: event.categories[0].id,
      runnerName: 'Test Runner',
      jerseySize: 'M',
      paymentMethod: 'QRIS',
    }),
  });
  assert.equal(duplicateResponse.status, 409);

  const registrationList = await fetch(`${baseUrl}/v1/registrations/me`, {
    headers: identity,
  });
  assert.equal((await registrationList.json()).data.length, 1);

  const form = new FormData();
  form.set('eventId', event.id);
  form.set('spot', 'Jl. Raya Darmo');
  form.set('bibs', registration.bib);
  form.set('price', '15000');
  form.set('photographerName', 'Test Photographer');
  form.set('file', new Blob(['test-image'], { type: 'image/jpeg' }), 'run.jpg');
  const uploadResponse = await fetch(`${baseUrl}/v1/photos`, {
    method: 'POST',
    headers: { Authorization: photographerIdentity.Authorization },
    body: form,
  });
  assert.equal(uploadResponse.status, 201);
  const { data: photo } = await uploadResponse.json();
  assert.match(photo.imageUrl, /\/uploads\//);

  const photographerPhotosResponse = await fetch(
    `${baseUrl}/v1/photographers/me/photos`,
    { headers: photographerIdentity },
  );
  assert.equal((await photographerPhotosResponse.json()).data.length, 1);

  const searchResponse = await fetch(
    `${baseUrl}/v1/photos?eventId=${event.id}&bib=${registration.bib}&spot=${encodeURIComponent('Jl. Raya Darmo')}`,
    { headers: identity },
  );
  const searchResults = (await searchResponse.json()).data;
  assert.equal(searchResults.length, 1);
  assert.equal(searchResults[0].purchased, false);

  const orderResponse = await fetch(`${baseUrl}/v1/orders`, {
    method: 'POST',
    headers: { ...identity, 'Content-Type': 'application/json' },
    body: JSON.stringify({ photoIds: [photo.id], paymentMethod: 'QRIS' }),
  });
  assert.equal(orderResponse.status, 201);
  const { data: order } = await orderResponse.json();
  assert.equal(order.total, 15000);

  const purchasedResponse = await fetch(`${baseUrl}/v1/orders/me/photos`, {
    headers: identity,
  });
  const purchased = (await purchasedResponse.json()).data;
  assert.equal(purchased.length, 1);
  assert.equal(purchased[0].purchased, true);

  const reportResponse = await fetch(`${baseUrl}/v1/photos/${photo.id}/report`, {
    method: 'POST',
    headers: { ...identity, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      reason: 'Saya ada di foto ini dan ingin foto disembunyikan',
    }),
  });
  assert.equal(reportResponse.status, 201);
  const hiddenPhotos = (await (await fetch(
    `${baseUrl}/v1/orders/me/photos`,
    { headers: identity },
  )).json()).data;
  assert.equal(hiddenPhotos[0].hidden, true);

  const statsResponse = await fetch(`${baseUrl}/v1/photographers/me/stats`, {
    headers: photographerIdentity,
  });
  const stats = (await statsResponse.json()).data;
  assert.deepEqual(stats, {
    totalPhotos: 1,
    totalSold: 1,
    grossRevenue: 15000,
    netRevenue: 13500,
  });
});

test('organizers can edit owned events and safely delete unregistered events', async () => {
  const organizerHeaders = await registerAndLogin(
    'organizer-two@example.com',
    'organizer',
  );
  const runnerHeaders = await registerAndLogin('event-runner@example.com');
  const otherOrganizerHeaders = await registerAndLogin('someone-else@example.com');
  const createEvent = async (name) => {
    const response = await fetch(`${baseUrl}/v1/events`, {
      method: 'POST',
      headers: organizerHeaders,
      body: JSON.stringify({
        name,
        description: 'Original description',
        imageUrl: '',
        date: new Date(Date.now() + 60 * 86400000).toISOString(),
        city: 'Jakarta',
        venue: 'GBK',
        organizer: 'Test Organizer',
        routeInfo: 'Start and finish at GBK',
        facilities: ['Water station'],
        photoSpots: ['Start'],
        categories: [{ name: '5K', distanceKm: 5, price: 100000, quota: 10 }],
      }),
    });
    assert.equal(response.status, 201);
    return (await response.json()).data;
  };

  const event = await createEvent('Editable Organizer Run');
  const registrationResponse = await fetch(`${baseUrl}/v1/registrations`, {
    method: 'POST',
    headers: runnerHeaders,
    body: JSON.stringify({
      eventId: event.id,
      categoryId: event.categories[0].id,
      runnerName: 'Event Runner',
      jerseySize: 'M',
      paymentMethod: 'QRIS',
    }),
  });
  assert.equal(registrationResponse.status, 201);

  const updatedDate = new Date(Date.now() + 90 * 86400000).toISOString();
  const updateBody = {
    ...event,
    name: 'Updated Organizer Run',
    description: 'Updated description',
    date: updatedDate,
    city: 'Bandung',
    venue: 'Gasibu',
    routeInfo: 'Updated route',
    facilities: ['Water station', 'Medical station'],
    photoSpots: ['Start', 'Finish'],
    categories: [
      {
        ...event.categories[0],
        name: '5K Updated',
        quota: 20,
      },
    ],
  };
  const unauthorizedUpdate = await fetch(`${baseUrl}/v1/events/${event.id}`, {
    method: 'PUT',
    headers: otherOrganizerHeaders,
    body: JSON.stringify(updateBody),
  });
  assert.equal(unauthorizedUpdate.status, 404);

  const updateResponse = await fetch(`${baseUrl}/v1/events/${event.id}`, {
    method: 'PUT',
    headers: organizerHeaders,
    body: JSON.stringify(updateBody),
  });
  assert.equal(updateResponse.status, 200);
  const { data: updatedEvent } = await updateResponse.json();
  assert.equal(updatedEvent.name, 'Updated Organizer Run');
  assert.equal(updatedEvent.categories[0].registered, 1);
  assert.equal(updatedEvent.categories[0].quota, 20);

  const ticketsResponse = await fetch(`${baseUrl}/v1/registrations/me`, {
    headers: runnerHeaders,
  });
  const [updatedTicket] = (await ticketsResponse.json()).data;
  assert.equal(updatedTicket.eventName, 'Updated Organizer Run');
  assert.equal(updatedTicket.venue, 'Gasibu');
  assert.equal(updatedTicket.categoryName, '5K Updated');

  const registeredEventDelete = await fetch(
    `${baseUrl}/v1/events/${event.id}`,
    { method: 'DELETE', headers: organizerHeaders },
  );
  assert.equal(registeredEventDelete.status, 409);

  const organizerEventsResponse = await fetch(
    `${baseUrl}/v1/events/organizer/me`,
    { headers: organizerHeaders },
  );
  const organizerEvents = (await organizerEventsResponse.json()).data;
  assert.ok(organizerEvents.some((item) => item.id === event.id));
  assert.equal(
    organizerEvents.some((item) => item.organizer === 'Pelari Kalcer Run Community'),
    false,
  );

  const disposableEvent = await createEvent('Disposable Organizer Run');
  const deleteResponse = await fetch(
    `${baseUrl}/v1/events/${disposableEvent.id}`,
    { method: 'DELETE', headers: organizerHeaders },
  );
  assert.equal(deleteResponse.status, 204);
  const publicEvents = (await (await fetch(`${baseUrl}/v1/events`)).json()).data;
  assert.equal(publicEvents.some((item) => item.id === disposableEvent.id), false);
});
