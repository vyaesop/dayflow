import {
  BadRequestException,
  CallHandler,
  ConflictException,
  ExecutionContext,
  HttpStatus,
  Injectable,
  NestInterceptor,
  UnprocessableEntityException,
} from '@nestjs/common';
import { HTTP_CODE_METADATA } from '@nestjs/common/constants';
import { Reflector } from '@nestjs/core';
import type { Request, Response } from 'express';
import { catchError, from, mergeMap, of, throwError, type Observable } from 'rxjs';
import type { AuthContext } from '../../common/auth-context';
import { IDEMPOTENCY_HEADER, IDEMPOTENT_REPLAYED_HEADER, parseIdempotencyKey, requestFingerprint } from './idempotency.logic';
import { IdempotencyService } from './idempotency.service';

const WRITE_METHODS = new Set(['POST', 'PUT', 'PATCH', 'DELETE']);
const HANDLED = Symbol('dayflow:idempotency-handled');

type IdempotentRequest = Request & {
  auth?: AuthContext;
  file?: Express.Multer.File;
  files?: Express.Multer.File[] | Record<string, Express.Multer.File[]>;
  [HANDLED]?: boolean;
};

/**
 * Makes authenticated writes safe to retry: a request carrying an
 * `Idempotency-Key` header runs once; repeating it (same user, same key,
 * same method/path/query/body) within 24 hours answers with the stored
 * response and `Idempotent-Replayed: true` instead of running again. The
 * same key with a different request answers 422 `idempotency_key_reused`;
 * while the first request is still running a duplicate answers 409
 * `idempotency_in_progress`. A request that fails is not stored, so a retry
 * with the same key runs again (failed writes commit nothing).
 *
 * Registered globally for every write route. Multipart uploads are parsed by
 * a route-level `FileInterceptor`, which runs after global interceptors, so
 * upload routes add this interceptor again after their `FileInterceptor`
 * (`@UseInterceptors(FileInterceptor(...), IdempotencyInterceptor)`): the
 * global instance steps aside for unparsed multipart bodies and the route
 * instance fingerprints the uploaded bytes.
 */
@Injectable()
export class IdempotencyInterceptor implements NestInterceptor {
  constructor(
    private readonly store: IdempotencyService,
    private readonly reflector: Reflector,
  ) {}

  async intercept(context: ExecutionContext, next: CallHandler): Promise<Observable<unknown>> {
    if (context.getType() !== 'http') return next.handle();
    const req = context.switchToHttp().getRequest<IdempotentRequest>();
    const res = context.switchToHttp().getResponse<Response>();
    if (!WRITE_METHODS.has(req.method) || req[HANDLED]) return next.handle();
    const parsed = parseIdempotencyKey(req.headers[IDEMPOTENCY_HEADER]);
    if (!parsed) return next.handle();
    if ('error' in parsed) throw new BadRequestException({ statusCode: 400, message: parsed.error, code: 'invalid_idempotency_key' });
    // Unauthenticated routes (sign-in, invitations) have no account to scope keys to.
    const auth = req.auth;
    if (!auth?.accountId || !auth.userId) return next.handle();
    // Multipart not parsed yet: the route-level instance (after multer) handles it.
    if (req.is('multipart/form-data') && !req.file && !req.files) return next.handle();
    req[HANDLED] = true;

    const path = (req.originalUrl ?? req.url).split('?')[0];
    const uploads = req.file ? [req.file] : Array.isArray(req.files) ? req.files : req.files ? Object.values(req.files).flat() : [];
    const requestHash = requestFingerprint({
      method: req.method,
      path,
      query: (req.query ?? {}) as Record<string, unknown>,
      body: req.body ?? null,
      files: uploads,
    });
    const reservation = await this.store.reserve({
      accountId: auth.accountId,
      userId: auth.userId,
      key: parsed.key,
      route: `${req.method} ${path}`.slice(0, 500),
      requestHash,
    });

    switch (reservation.kind) {
      case 'mismatch':
        throw new UnprocessableEntityException({
          statusCode: 422,
          message: 'This Idempotency-Key was already used for a different request',
          code: 'idempotency_key_reused',
        });
      case 'in_progress':
        throw new ConflictException({
          statusCode: 409,
          message: 'A request with this Idempotency-Key is still being processed; retry shortly',
          code: 'idempotency_in_progress',
        });
      case 'replay':
        res.status(reservation.statusCode);
        res.setHeader(IDEMPOTENT_REPLAYED_HEADER, 'true');
        return of(reservation.body);
      case 'proceed': {
        const id = reservation.id;
        const status = this.successStatus(context, req.method);
        return next.handle().pipe(
          mergeMap((body) => from(this.store.complete(id, status, body).then(() => body))),
          catchError((err: unknown) => from(this.store.release(id).catch(() => undefined)).pipe(mergeMap(() => throwError(() => err)))),
        );
      }
    }
  }

  /** The status Nest will answer with: the route's `@HttpCode`, else 201 for POST and 200 otherwise. */
  private successStatus(context: ExecutionContext, method: string): number {
    const fixed = this.reflector.get<number | undefined>(HTTP_CODE_METADATA, context.getHandler());
    return fixed ?? (method === 'POST' ? HttpStatus.CREATED : HttpStatus.OK);
  }
}
