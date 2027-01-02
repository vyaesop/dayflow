import { Global, Module } from '@nestjs/common';
import { APP_INTERCEPTOR } from '@nestjs/core';
import { IdempotencyInterceptor } from './idempotency.interceptor';
import { IdempotencyService } from './idempotency.service';

/**
 * `Idempotency-Key` support for every authenticated write (see
 * docs/architecture/offline.md). Global so upload routes can add the
 * interceptor after their `FileInterceptor`.
 */
@Global()
@Module({
  providers: [IdempotencyService, IdempotencyInterceptor, { provide: APP_INTERCEPTOR, useExisting: IdempotencyInterceptor }],
  exports: [IdempotencyService, IdempotencyInterceptor],
})
export class IdempotencyModule {}
