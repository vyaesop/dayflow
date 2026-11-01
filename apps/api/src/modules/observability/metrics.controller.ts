import { Controller, Get, Headers, Logger, Res, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { ApiExcludeController } from '@nestjs/swagger';
import { SkipThrottle } from '@nestjs/throttler';
import type { Response } from 'express';
import { createHash, timingSafeEqual } from 'node:crypto';
import type { Env } from '../../config/env';
import { MetricsService } from './metrics.service';

/**
 * Constant-time bearer check. Both sides are hashed first so the comparison
 * length never depends on the secret.
 */
export function metricsAuthorized(expectedToken: string | undefined, authorization: string | undefined): boolean {
  if (!expectedToken) return true;
  if (!authorization?.startsWith('Bearer ')) return false;
  const digest = (v: string) => createHash('sha256').update(v).digest();
  return timingSafeEqual(digest(authorization.slice(7)), digest(expectedToken));
}

/** Prometheus scrape endpoint (`/metrics`, outside the /v1 prefix). */
@ApiExcludeController()
@SkipThrottle()
@Controller()
export class MetricsController {
  private readonly token: string | undefined;

  constructor(
    private readonly metrics: MetricsService,
    config: ConfigService<Env, true>,
  ) {
    this.token = config.get('METRICS_TOKEN', { infer: true });
    if (!this.token && config.get('NODE_ENV', { infer: true }) === 'production') {
      new Logger('Metrics').warn('METRICS_TOKEN is unset — /metrics is publicly readable');
    }
  }

  @Get('metrics')
  async scrape(@Headers('authorization') authorization: string | undefined, @Res() res: Response): Promise<void> {
    if (!metricsAuthorized(this.token, authorization)) {
      throw new UnauthorizedException('Metrics require a valid bearer token');
    }
    const { contentType, body } = await this.metrics.render();
    res.setHeader('Content-Type', contentType);
    res.setHeader('Cache-Control', 'no-store');
    res.send(body);
  }
}
