import 'dotenv/config';

import { resolve } from 'node:path';
import { createApp } from './app.js';
import { createDatabase } from './database.js';

const port = Number(process.env.PORT ?? 3000);
const host = process.env.HOST ?? '127.0.0.1';
const dbPath = process.env.DB_PATH ?? './data/pelari-kalcer.sqlite';
const uploadDir = process.env.UPLOAD_DIR ?? './uploads';
const feePercent = Number(process.env.PLATFORM_FEE_PERCENT ?? 10);

if (!Number.isInteger(port) || port < 1 || port > 65535) {
  throw new Error('PORT must be a valid TCP port.');
}
if (!Number.isInteger(feePercent) || feePercent < 0 || feePercent > 100) {
  throw new Error('PLATFORM_FEE_PERCENT must be from 0 to 100.');
}

const db = createDatabase(resolve(dbPath));
const app = await createApp({
  db,
  uploadDir: resolve(uploadDir),
  platformFeePercent: feePercent,
  corsOrigin: process.env.CORS_ORIGIN ?? '*',
});
const server = app.listen(port, host, () => {
  console.log(`Pelari Kalcer API listening at http://${host}:${port}`);
});

function shutdown() {
  server.close(() => {
    db.close();
    process.exit(0);
  });
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
