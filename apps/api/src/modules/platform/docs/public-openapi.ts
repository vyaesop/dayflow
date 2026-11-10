import { Logger, type INestApplication } from '@nestjs/common';
import { DocumentBuilder, SwaggerModule, type OpenAPIObject } from '@nestjs/swagger';
import type { Request, Response } from 'express';
import { API_SCOPE_DESCRIPTIONS, API_SCOPE_EXTENSION, API_SCOPES } from '../../../common/api-scopes';
import { DEPRECATION_EXTENSION, type DeprecationInfo } from '../../../common/deprecation';

export const PUBLIC_API_VERSION = '2026-11-01';
const METHODS = ['get', 'put', 'post', 'delete', 'options', 'head', 'patch', 'trace'] as const;
const READ = new Set(['get', 'head', 'options']);

type Operation = Record<string, unknown> & { description?: string; security?: unknown; deprecated?: boolean };

/**
 * Reduces the full (internal) OpenAPI document to the public, token
 * authenticated surface: only operations opened to API tokens with
 * `@ApiTokenScope` survive, each annotated with the scope it needs, and
 * only the schemas they reference are kept. Pure, so it is unit-tested.
 */
export function buildPublicOpenApi(full: OpenAPIObject, options: { serverUrl?: string } = {}): OpenAPIObject {
  const paths: Record<string, Record<string, Operation>> = {};
  for (const [path, item] of Object.entries(full.paths ?? {})) {
    const kept: Record<string, Operation> = {};
    for (const method of METHODS) {
      const op = (item as Record<string, Operation | undefined>)[method];
      const rule = op?.[API_SCOPE_EXTENSION] as { any?: string; read?: string; write?: string } | undefined;
      if (!op || !rule) continue;
      const scope = rule.any ?? (READ.has(method) ? rule.read : rule.write);
      const rest: Operation = { ...op };
      const deprecation = rest[DEPRECATION_EXTENSION];
      delete rest[API_SCOPE_EXTENSION];
      delete rest[DEPRECATION_EXTENSION];
      const out: Operation = {
        ...rest,
        security: [{ apiToken: [] }],
        'x-required-scope': scope,
        description: [`Required token scope: \`${scope}\`.`, rest.description].filter(Boolean).join('\n\n'),
      };
      if (deprecation) {
        const info = deprecation as DeprecationInfo;
        out.deprecated = true;
        out['x-sunset'] = info.sunset ?? null;
        out.description += `\n\n**Deprecated** since ${info.since}${info.sunset ? `, removal after ${info.sunset}` : ''}${
          info.replacement ? `. Use ${info.replacement} instead.` : '.'
        }`;
      }
      kept[method] = out;
    }
    if (Object.keys(kept).length) paths[path] = kept;
  }

  const allSchemas = (full.components?.schemas ?? {}) as Record<string, unknown>;
  const schemas: Record<string, unknown> = {};
  const queue = collectRefs(paths);
  while (queue.length) {
    const name = queue.pop()!;
    if (schemas[name] || !allSchemas[name]) continue;
    schemas[name] = allSchemas[name];
    queue.push(...collectRefs(allSchemas[name]));
  }

  return {
    openapi: full.openapi ?? '3.0.0',
    info: {
      title: 'Dayflow Public API',
      version: PUBLIC_API_VERSION,
      description: [
        'Token-authenticated REST API for Dayflow. Authenticate with `Authorization: Bearer dfp_…` (personal) or `dfa_…` (account admin) tokens.',
        '',
        'Scopes: ' + API_SCOPES.map((s) => `\`${s}\` — ${API_SCOPE_DESCRIPTIONS[s]}`).join('; ') + '.',
        '',
        'Rate limits: a token bucket per token (see the `RateLimit-*` response headers); 429 responses carry `Retry-After`.',
        'Versioning: the URL major version (`/v1`) only changes for breaking changes; deprecated operations answer with `Deprecation`/`Sunset` headers. See docs/api/versioning.md.',
      ].join('\n'),
    },
    servers: [{ url: options.serverUrl ?? '/' }],
    tags: full.tags,
    paths: paths as OpenAPIObject['paths'],
    components: {
      securitySchemes: {
        apiToken: { type: 'http', scheme: 'bearer', bearerFormat: 'dfp_… | dfa_…', description: 'Dayflow API token' },
      },
      schemas: schemas as never,
    },
  };
}

function collectRefs(node: unknown): string[] {
  const out: string[] = [];
  const json = JSON.stringify(node ?? null);
  for (const match of json.matchAll(/"#\/components\/schemas\/([^"]+)"/g)) out.push(match[1]);
  return out;
}

/**
 * Serves the public document at GET /v1/openapi.json — in production too
 * (Swagger UI and the full document stay dev-only). Built lazily on the
 * first request and cached.
 */
export function mountPublicOpenApi(app: INestApplication): void {
  let cached: OpenAPIObject | null = null;
  const http = app.getHttpAdapter();
  http.get('/v1/openapi.json', (_req: Request, res: Response) => {
    try {
      if (!cached) {
        const full = SwaggerModule.createDocument(app, new DocumentBuilder().setTitle('Dayflow API').setVersion('1').build());
        cached = buildPublicOpenApi(full, { serverUrl: process.env.PUBLIC_BASE_URL || '/' });
      }
      res.setHeader('Cache-Control', 'public, max-age=300');
      res.setHeader('X-Dayflow-Api-Version', PUBLIC_API_VERSION);
      res.json(cached);
    } catch (err) {
      new Logger('PublicApiDocs').error(`Could not build /v1/openapi.json: ${String(err)}`);
      res.status(500).json({ statusCode: 500, message: 'Could not build the OpenAPI document' });
    }
  });
}
