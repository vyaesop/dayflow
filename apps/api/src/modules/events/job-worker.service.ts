import { Injectable, Logger, OnModuleDestroy } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { Env } from '../../config/env';
import { EventStream } from './event-stream.service';
import { JobsService } from './jobs.service';

/**
 * The long-running drain loop. Started by `main.ts` (unless
 * `JOBS_WORKER=off`) and by the dedicated `worker.ts` entrypoint; never on
 * serverless, where `/v1/internal/jobs/drain` does the same work per cron
 * tick. It sleeps `JOBS_POLL_MS` between empty polls and is woken early by
 * NOTIFY `dayflow_jobs` (or the in-process after-commit hook).
 */
@Injectable()
export class JobWorker implements OnModuleDestroy {
  private readonly logger = new Logger(JobWorker.name);
  private running = false;
  private loop: Promise<void> | null = null;
  private wake: (() => void) | null = null;
  private kicked = false;
  private unsubscribe: (() => void) | null = null;

  constructor(
    private readonly jobs: JobsService,
    private readonly stream: EventStream,
    private readonly config: ConfigService<Env, true>,
  ) {}

  get isRunning(): boolean {
    return this.running;
  }

  start(): void {
    if (this.running) return;
    this.running = true;
    this.unsubscribe = this.stream.onJobsAvailable(() => this.kick());
    void this.stream.start();
    this.loop = this.run();
    this.logger.log(`Job worker ${this.jobs.workerId} started`);
  }

  /** Ends the loop after the in-flight batch; resolves once it has. */
  async stop(): Promise<void> {
    if (!this.running) return;
    this.running = false;
    this.unsubscribe?.();
    this.kick();
    await this.loop;
  }

  async onModuleDestroy(): Promise<void> {
    await this.stop();
  }

  private kick(): void {
    this.kicked = true;
    this.wake?.();
  }

  private async run(): Promise<void> {
    const pollMs = this.config.get('JOBS_POLL_MS', { infer: true });
    let failures = 0;
    while (this.running) {
      this.kicked = false;
      try {
        const result = await this.jobs.drain({ maxJobs: 50 });
        failures = 0;
        if (result.claimed > 0) continue; // there may be more right away
      } catch (err) {
        failures += 1;
        this.logger.warn(`Job drain failed: ${(err as Error).message}`);
      }
      if (!this.running || this.kicked) continue;
      // Back off further while the database is unreachable.
      await this.sleep(failures ? Math.min(30_000, pollMs * 2 ** failures) : pollMs);
    }
  }

  private sleep(ms: number): Promise<void> {
    return new Promise((resolve) => {
      const timer = setTimeout(done, ms);
      function done() {
        clearTimeout(timer);
        resolve();
      }
      this.wake = () => {
        this.wake = null;
        done();
      };
    });
  }
}
