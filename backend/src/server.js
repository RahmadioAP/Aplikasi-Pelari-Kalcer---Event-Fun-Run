import 'dotenv/config';

import { resolve } from 'node:path';
import { createApp } from './app.js';
import { createDatabase } from './database.js';

const port = Number(process.env.PORT ?? 3000);
const host = process.env.HOST ?? '127.0.0.1';
const uploadDir = process.env.UPLOAD_DIR ?? './uploads';
const feePercent = Number(process.env.PLATFORM_FEE_PERCENT ?? 10);
const authTokenSecret = process.env.AUTH_TOKEN_SECRET;

if (!Number.isInteger(port) || port < 1 || port > 65535) {
  throw new Error('PORT must be a valid TCP port.');
}
if (!Number.isInteger(feePercent) || feePercent < 0 || feePercent > 100) {
  throw new Error('PLATFORM_FEE_PERCENT must be from 0 to 100.');
}
if (
  typeof authTokenSecret !== 'string' ||
  Buffer.byteLength(authTokenSecret, 'utf8') < 32
) {
  throw new Error('AUTH_TOKEN_SECRET must contain at least 32 bytes.');
}

const db = await createDatabase();
const app = await createApp({
  db,
  uploadDir: resolve(uploadDir),
  platformFeePercent: feePercent,
  corsOrigin: process.env.CORS_ORIGIN ?? '*',
  authTokenSecret,
});
const server = app.listen(port, host, () => {
  console.log(`Pelari Kalcer API listening at http://${host}:${port}`);
});

function shutdown() {
  server.close(async (serverError) => {
    if (serverError) {
      console.error('Could not close the HTTP server cleanly:', serverError);
      process.exitCode = 1;
    }
    try {
      await db.close();
    } catch (error) {
      console.error('Could not close the PostgreSQL pool cleanly:', error);
      process.exitCode = 1;
    }
  });
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
