import { Controller, Get, Inject, ServiceUnavailableException } from '@nestjs/common';
import { ApiOperation, ApiTags } from '@nestjs/swagger';
import { SkipThrottle } from '@nestjs/throttler';
import { sql } from 'drizzle-orm';
import { Database, DRIZZLE } from '../../db/db.module';
import { LifecycleService } from '../observability/lifecycle.service';

const startedAt = Date.now();

/**
 * Two probes with different jobs:
 * - `/healthz` (liveness) answers as long as the process can serve HTTP. It
 *   deliberately ignores the database: a Postgres blip should make instances
 *   stop taking traffic, not get them restarted in a loop.
 * - `/readyz` (readiness) also proves the database answers, and fails as soon
 *   as a graceful shutdown begins so load balancers drain the instance.
 */
@ApiTags('health')
@SkipThrottle()
@Controller()
export class HealthController {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly lifecycle: LifecycleService,
  ) {}

  @Get('healthz')
  @ApiOperation({ summary: 'Liveness check (unauthenticated)' })
  health(): { ok: true; uptimeSec: number } {
    return { ok: true, uptimeSec: Math.round((Date.now() - startedAt) / 1000) };
  }

  @Get('readyz')
  @ApiOperation({ summary: 'Readiness check: database reachable and not shutting down (unauthenticated)' })
  async ready(): Promise<{ ok: true; checks: { database: 'ok' } }> {
    if (this.lifecycle.draining) {
      throw new ServiceUnavailableException({ ok: false, message: 'Shutting down' });
    }
    let timer: NodeJS.Timeout | undefined;
    try {
      await Promise.race([
        this.db.execute(sql`select 1`),
        new Promise((_, reject) => {
          timer = setTimeout(() => reject(new Error('db timeout')), 5_000);
        }),
      ]);
    } catch {
      throw new ServiceUnavailableException({ ok: false, message: 'Database is unreachable' });
    } finally {
      clearTimeout(timer);
    }
    return { ok: true, checks: { database: 'ok' } };
  }
}
