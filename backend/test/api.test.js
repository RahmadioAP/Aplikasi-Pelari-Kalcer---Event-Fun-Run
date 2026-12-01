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

before(async () => {
  temporaryDirectory = await mkdtemp(join(tmpdir(), 'pelari-kalcer-api-'));
  db = createSqliteTestDatabase();
  const app = await createApp({
    db,
    uploadDir: join(temporaryDirectory, 'uploads'),
  });
  server = app.listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

after(async () => {
  if (server) await new Promise((resolve, reject) => server.close((error) => error ? reject(error) : resolve()));
  await db?.close();
  if (temporaryDirectory) {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
});

test('REST API supports events, registration, and the photographer photo flow', async () => {
  const healthResponse = await fetch(`${baseUrl}/health`);
  assert.deepEqual(await healthResponse.json(), { status: 'ok' });

  const unauthorizedResponse = await fetch(`${baseUrl}/v1/registrations/me`);
  assert.equal(unauthorizedResponse.status, 401);

  const eventsResponse = await fetch(`${baseUrl}/v1/events`);
  assert.equal(eventsResponse.status, 200);
  const { data: events } = await eventsResponse.json();
  assert.ok(events.length >= 2);

  const createEventResponse = await fetch(`${baseUrl}/v1/events`, {
    method: 'POST',
    headers: {
      'X-User-Email': 'organizer@example.com',
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      name: 'Bandung Test Run',
      date: new Date(Date.now() + 40 * 86400000).toISOString(),
      city: 'Bandung',
      venue: 'Gasibu',
      organizer: 'Test Organizer',
      categories: [{ name: '5K', distanceKm: 5, price: 100000, quota: 200 }],
      photoSpots: ['Start'],
    }),
  });
  assert.equal(createEventResponse.status, 201);
  const { data: createdEvent } = await createEventResponse.json();
  assert.equal(createdEvent.city, 'Bandung');

  const filteredResponse = await fetch(`${baseUrl}/v1/events?q=surabaya&distance=5`);
  const { data: filteredEvents } = await filteredResponse.json();
  assert.equal(filteredEvents.length, 1);
  assert.equal(filteredEvents[0].city, 'Surabaya');

  const event = events.find((item) => item.city === 'Surabaya');
  const identity = { 'X-User-Email': 'runner@example.com' };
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
  form.set('spot', event.photoSpots[0]);
  form.set('bibs', registration.bib);
  form.set('price', '15000');
  form.set('photographerName', 'Test Photographer');
  form.set('file', new Blob(['test-image'], { type: 'image/jpeg' }), 'run.jpg');
  const photographerIdentity = { 'X-User-Email': 'photo@example.com' };
  const uploadResponse = await fetch(`${baseUrl}/v1/photos`, {
    method: 'POST',
    headers: photographerIdentity,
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
    `${baseUrl}/v1/photos?eventId=${event.id}&bib=${registration.bib}`,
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
  const organizerHeaders = {
    'X-User-Email': 'organizer@example.com',
    'Content-Type': 'application/json',
  };
  const runnerHeaders = {
    'X-User-Email': 'event-runner@example.com',
    'Content-Type': 'application/json',
  };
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
    headers: {
      'X-User-Email': 'someone-else@example.com',
      'Content-Type': 'application/json',
    },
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
    headers: { 'X-User-Email': 'event-runner@example.com' },
  });
  const [updatedTicket] = (await ticketsResponse.json()).data;
  assert.equal(updatedTicket.eventName, 'Updated Organizer Run');
  assert.equal(updatedTicket.venue, 'Gasibu');
  assert.equal(updatedTicket.categoryName, '5K Updated');

  const registeredEventDelete = await fetch(
    `${baseUrl}/v1/events/${event.id}`,
    { method: 'DELETE', headers: { 'X-User-Email': 'organizer@example.com' } },
  );
  assert.equal(registeredEventDelete.status, 409);

  const organizerEventsResponse = await fetch(
    `${baseUrl}/v1/events/organizer/me`,
    { headers: { 'X-User-Email': 'organizer@example.com' } },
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
    { method: 'DELETE', headers: { 'X-User-Email': 'organizer@example.com' } },
  );
  assert.equal(deleteResponse.status, 204);
  const publicEvents = (await (await fetch(`${baseUrl}/v1/events`)).json()).data;
  assert.equal(publicEvents.some((item) => item.id === disposableEvent.id), false);
});
