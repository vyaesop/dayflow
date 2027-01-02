import { Global, Module } from '@nestjs/common';
import { ErrorReporter } from './error-reporter.service';
import { LifecycleService } from './lifecycle.service';
import { MetricsController } from './metrics.controller';
import { MetricsService } from './metrics.service';

/**
 * Metrics, error reporting and shutdown state. Global because the exception
 * filter, health checks and bootstrap code all need the same instances.
 */
@Global()
@Module({
  controllers: [MetricsController],
  providers: [MetricsService, ErrorReporter, LifecycleService],
  exports: [MetricsService, ErrorReporter, LifecycleService],
})
export class ObservabilityModule {}
