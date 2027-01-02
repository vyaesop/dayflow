import { INestApplication, ValidationPipe } from '@nestjs/common';
import { DocumentBuilder, SwaggerModule, type OpenAPIObject } from '@nestjs/swagger';
import { json } from 'express';
import helmet from 'helmet';
import { requestIdMiddleware } from './common/request-context';
import { tenantScopeMiddleware } from './db/tenant-scope';
import { MetricsService } from './modules/observability/metrics.service';
import { mountPublicOpenApi } from './modules/platform/docs/public-openapi';

/**
 * Configuration shared by the long-running (`main.ts`) and serverless
 * (`serverless.ts`) entrypoints, so security posture can never drift between
 * the two.
 *
 * Returns the OpenAPI document in non-production (where /docs is mounted),
 * null in production (no public API explorer).
 */
export function configureApp(app: INestApplication): OpenAPIObject | null {
  const production = process.env.NODE_ENV === 'production';

  // Request id first, so every later middleware, log line and error carries it;
  // metrics next, so the latency histogram covers the whole pipeline.
  app.use(requestIdMiddleware);
  // The request's database tenant scope (row-level security); guards bind the account.
  app.use(tenantScopeMiddleware);
  app.use(app.get(MetricsService).middleware());
  app.use(helmet());
  // Files sent as JSON outgrow the default 100kb body limit. Vercel stops at 4.5 MB.
  app.use(['/v1/boards/:id/geojson', '/v1/packs/validate', '/v1/packs/preview', '/v1/packs/install', '/v1/documents'], json({ limit: '4mb' }));
  // Nest leaves out its own JSON parser once it sees one, so add the default for every other route.
  app.use(json());
  app.setGlobalPrefix('v1', { exclude: ['healthz', 'readyz', 'metrics', 'invite/:token', 'f/:token'] });
  app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));

  const corsOrigins = (process.env.CORS_ORIGINS ?? '')
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean);
  // An empty list in production means "no browser origins" — never reflect-any.
  // (Native apps are unaffected: they don't send an Origin header.)
  app.enableCors({ origin: corsOrigins.length ? corsOrigins : production ? false : true });

  // The public (token) API's OpenAPI document is served in every environment.
  mountPublicOpenApi(app);

  if (production) return null;

  const swaggerConfig = new DocumentBuilder()
    .setTitle('Dayflow API')
    .setDescription('Work management platform — boards, items, collaboration.')
    .setVersion('0.1.0')
    .addBearerAuth()
    .build();
  const document = SwaggerModule.createDocument(app, swaggerConfig);
  SwaggerModule.setup('docs', app, document);
  return document;
}
