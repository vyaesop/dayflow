import { Injectable } from '@nestjs/common';
import { AsyncLocalStorage } from 'node:async_hooks';
import type { DomainEvent } from './event-types';

/** What one transaction produced, handed to listeners only after it committed. */
export interface CommitBucket {
  events: DomainEvent[];
  jobs: boolean;
}

/**
 * Tracks the events and jobs recorded inside `EventsService.transaction()`
 * so they can be announced in-process right after COMMIT — the fast path,
 * and the only path when no LISTEN connection is available (Neon pooled
 * URLs). A rolled-back transaction simply drops its bucket.
 */
@Injectable()
export class CommitScope {
  private readonly storage = new AsyncLocalStorage<CommitBucket>();

  async run<T>(fn: () => Promise<T>): Promise<{ result: T; bucket: CommitBucket }> {
    const bucket: CommitBucket = { events: [], jobs: false };
    const result = await this.storage.run(bucket, fn);
    return { result, bucket };
  }

  noteEvent(event: DomainEvent): void {
    this.storage.getStore()?.events.push(event);
  }

  noteJobs(): void {
    const bucket = this.storage.getStore();
    if (bucket) bucket.jobs = true;
  }
}
