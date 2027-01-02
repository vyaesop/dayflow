import { Controller, Get, HttpCode, Post, Req, ServiceUnavailableException, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { ApiExcludeController } from '@nestjs/swagger';
import { SkipThrottle } from '@nestjs/throttler';
import type { Request } from 'express';
import type { Env } from '../../config/env';
import { JobsService, type DrainResult } from './jobs.service';
import { bearerToken, secretsMatch } from './queue-logic';

/** Leave headroom under the function's `maxDuration` (vercel.json) for the response. */
const DRAIN_BUDGET_MS = 20_000;

/**
 * Serverless job runner: Vercel Cron calls this every minute (GET, with
 * `Authorization: Bearer $CRON_SECRET`); any other scheduler can POST.
 * It enqueues due recurring jobs and drains the queue for up to ~20s.
 * Long-running hosts do not need it — their in-process worker drains
 * continuously — but calling it there is harmless.
 */
@ApiExcludeController()
@SkipThrottle()
@Controller('internal/jobs')
export class JobsController {
  constructor(
    private readonly jobs: JobsService,
    private readonly config: ConfigService<Env, true>,
  ) {}

  @Post('drain')
  @HttpCode(200)
  drainPost(@Req() request: Request): Promise<DrainResult> {
    return this.drain(request);
  }

  /** Vercel Cron only issues GET requests. */
  @Get('drain')
  drainGet(@Req() request: Request): Promise<DrainResult> {
    return this.drain(request);
  }

  private async drain(request: Request): Promise<DrainResult> {
    const secret = this.config.get('CRON_SECRET', { infer: true });
    if (!secret) throw new ServiceUnavailableException('Job draining is not configured (CRON_SECRET is unset)');
    if (!secretsMatch(bearerToken(request.headers.authorization), secret)) {
      throw new UnauthorizedException('Invalid cron secret');
    }
    return this.jobs.drain({ maxJobs: 200, deadline: Date.now() + DRAIN_BUDGET_MS });
  }
}
