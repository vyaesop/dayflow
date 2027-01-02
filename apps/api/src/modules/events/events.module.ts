import { Global, Module, OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { Env } from '../../config/env';
import { CommitScope } from './commit-scope';
import { EventStream } from './event-stream.service';
import { EventsService } from './events.service';
import { JobWorker } from './job-worker.service';
import { JobsController } from './jobs.controller';
import { JobsService } from './jobs.service';

/**
 * Event backbone and job queue (see `EventsService` and `JobsService`).
 * Global so every write path can record events without import churn.
 */
@Global()
@Module({
  controllers: [JobsController],
  providers: [CommitScope, EventStream, JobsService, EventsService, JobWorker],
  exports: [EventsService, JobsService, EventStream, JobWorker],
})
export class EventsModule implements OnModuleInit {
  constructor(
    private readonly jobs: JobsService,
    private readonly config: ConfigService<Env, true>,
  ) {}

  onModuleInit(): void {
    // A deliberately failing queue so the integration suite can observe
    // retries and dead-lettering end to end. Never registered in production.
    if (this.config.get('NODE_ENV', { infer: true }) === 'test') {
      this.jobs.register<{ message?: string }>('test.always_fail', async (payload) => {
        throw new Error(payload.message ?? 'deliberate failure');
      });
    }
  }
}
