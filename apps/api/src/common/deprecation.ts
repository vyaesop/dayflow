import { applyDecorators, CallHandler, ExecutionContext, Injectable, NestInterceptor, SetMetadata } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { ApiExtension } from '@nestjs/swagger';
import type { Response } from 'express';
import type { Observable } from 'rxjs';

/**
 * Endpoint deprecation (see docs/api/versioning.md).
 *
 *   @Deprecated({ since: '2026-11-01', sunset: '2027-05-01', replacement: 'POST /v1/updates/:id/reactions' })
 *
 * Responses then carry
 *   Deprecation: @<unix seconds of `since`>         (RFC 9745)
 *   Sunset: <HTTP-date of `sunset`>                  (RFC 8594)
 *   Link: <docs url>; rel="deprecation"             (and rel="successor-version" when given)
 * and the operation is flagged `deprecated: true` in the OpenAPI documents.
 */
export interface DeprecationInfo {
  /** ISO date the deprecation was announced. */
  since: string;
  /** ISO date after which the endpoint may be removed (≥ 6 months after `since` for public endpoints). */
  sunset?: string;
  /** Human pointer to what to use instead. */
  replacement?: string;
  /** Docs link; defaults to the versioning policy. */
  link?: string;
}

export const DEPRECATION_METADATA = 'dayflow:deprecated';
export const DEPRECATION_EXTENSION = 'x-dayflow-deprecation';
export const DEFAULT_DEPRECATION_LINK = 'https://docs.dayflow.app/api/versioning';

export function Deprecated(info: DeprecationInfo) {
  return applyDecorators(SetMetadata(DEPRECATION_METADATA, info), ApiExtension(DEPRECATION_EXTENSION, { ...info }));
}

/** Header values for a deprecation (pure, unit-tested). */
export function deprecationHeaders(info: DeprecationInfo): Record<string, string> {
  const headers: Record<string, string> = {
    Deprecation: `@${Math.floor(Date.parse(info.since) / 1000)}`,
  };
  if (info.sunset) headers.Sunset = new Date(Date.parse(info.sunset)).toUTCString();
  const links = [`<${info.link ?? DEFAULT_DEPRECATION_LINK}>; rel="deprecation"`];
  headers.Link = links.join(', ');
  return headers;
}

@Injectable()
export class DeprecationInterceptor implements NestInterceptor {
  constructor(private readonly reflector: Reflector) {}

  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    if (context.getType() === 'http') {
      const info = this.reflector.getAllAndOverride<DeprecationInfo | undefined>(DEPRECATION_METADATA, [
        context.getHandler(),
        context.getClass(),
      ]);
      if (info) {
        const res = context.switchToHttp().getResponse<Response>();
        for (const [name, value] of Object.entries(deprecationHeaders(info))) res.setHeader(name, value);
      }
    }
    return next.handle();
  }
}
