import { BeforeApplicationShutdown, Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { Env } from '../../config/env';

/**
 * Tracks whether this instance is shutting down, for /readyz.
 *
 * Nest's shutdown order is: onModuleDestroy → beforeApplicationShutdown →
 * HTTP server close (in-flight requests finish, idle keep-alives drop) →
 * onApplicationShutdown (DB pool, Sentry flush). Flipping `draining` here and
 * then waiting SHUTDOWN_DRAIN_DELAY_MS gives a load balancer polling /readyz
 * time to stop routing new requests before the listener goes away.
 */
@Injectable()
export class LifecycleService implements BeforeApplicationShutdown {
  private readonly logger = new Logger('Lifecycle');
  private readonly drainDelayMs: number;
  private drainingSince: Date | null = null;

  constructor(config: ConfigService<Env, true>) {
    this.drainDelayMs = config.get('SHUTDOWN_DRAIN_DELAY_MS', { infer: true }) ?? 0;
  }

  get draining(): boolean {
    return this.drainingSince !== null;
  }

  async beforeApplicationShutdown(signal?: string): Promise<void> {
    this.drainingSince = new Date();
    this.logger.log(
      `Shutting down${signal ? ` on ${signal}` : ''}; readiness is now failing` +
        (this.drainDelayMs ? `, draining for ${this.drainDelayMs}ms` : ''),
    );
    if (this.drainDelayMs) await new Promise((r) => setTimeout(r, this.drainDelayMs));
  }
}
