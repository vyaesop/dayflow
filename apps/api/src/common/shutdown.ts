import { Logger } from '@nestjs/common';

/**
 * Backstop for graceful shutdown. `app.enableShutdownHooks()` makes Nest run
 * its close sequence on SIGTERM/SIGINT (readiness fails → drain delay → HTTP
 * server stops accepting and waits for in-flight requests → DB pool closes),
 * but a request that never finishes, or a hook that hangs, would keep a
 * terminating container alive until the orchestrator SIGKILLs it mid-write.
 * This timer turns that into a logged, non-zero exit at a known deadline.
 *
 * The timer is unref'd, so a clean shutdown exits without waiting for it.
 */
export function installShutdownWatchdog(timeoutMs: number, logger = new Logger('Shutdown')): void {
  for (const signal of ['SIGTERM', 'SIGINT'] as const) {
    process.once(signal, () => {
      setTimeout(() => {
        logger.error(`Graceful shutdown exceeded ${timeoutMs}ms after ${signal}; forcing exit`);
        process.exit(1);
      }, timeoutMs).unref();
    });
  }
}
