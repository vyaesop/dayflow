import 'reflect-metadata';
import { Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { JobWorker } from './modules/events/job-worker.service';

/**
 * Dedicated job worker: the same application graph as the API (so every
 * handler and event subscriber is registered) but no HTTP listener and no
 * WebSocket gateway — it only drains the Postgres queue. Run it with
 * `npm run worker` next to API instances started with `JOBS_WORKER=off`, or
 * alongside a serverless deployment for sub-minute job latency.
 */
async function bootstrap(): Promise<void> {
  const app = await NestFactory.createApplicationContext(AppModule);
  app.enableShutdownHooks();
  app.get(JobWorker).start();
  new Logger('Worker').log('Dayflow job worker running');
}

void bootstrap();
