import {
  ArgumentsHost,
  Body,
  CanActivate,
  Catch,
  Controller,
  Delete,
  ExceptionFilter,
  ExecutionContext,
  Get,
  HttpCode,
  HttpException,
  Injectable,
  Param,
  Patch,
  Post,
  Put,
  Query,
  Req,
  UseFilters,
  UseGuards,
  UseInterceptors,
  type CallHandler,
  type NestInterceptor,
} from '@nestjs/common';
import { ApiBearerAuth, ApiExcludeController, ApiOperation, ApiTags } from '@nestjs/swagger';
import type { Request, Response } from 'express';
import type { Observable } from 'rxjs';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { bindRequestAccount, withRlsBypass } from '../../db/tenant-scope';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { ipAllowed, normalizeIp } from '../security/cidr';
import { SecurityPolicyService } from '../security/security-policy.service';
import { SCHEMA_ERROR, SCHEMA_GROUP, SCHEMA_USER, ScimService, type ScimCaller } from './scim.service';

type ScimRequest = Request & { scim: ScimCaller };

@Injectable()
export class ScimAuthGuard implements CanActivate {
  constructor(
    private readonly scim: ScimService,
    private readonly policy: SecurityPolicyService,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const req = context.switchToHttp().getRequest<ScimRequest>();
    const header = req.headers.authorization ?? '';
    // The token is looked up across accounts (it is what names the account).
    const accountId = header.startsWith('Bearer ')
      ? await withRlsBypass('scim.token-lookup', () => this.scim.authenticate(header.slice(7).trim()))
      : null;
    if (!accountId) throw new HttpException({ schemas: [SCHEMA_ERROR], status: '401', detail: 'Invalid SCIM token' }, 401);
    bindRequestAccount(accountId);
    const ip = normalizeIp(req.ip ?? req.socket?.remoteAddress);
    // The account's IP allowlist applies to the provisioning client too.
    if (!ipAllowed(ip, await this.policy.allowlistFor(accountId))) {
      throw new HttpException({ schemas: [SCHEMA_ERROR], status: '403', detail: 'Access from this address is not allowed' }, 403);
    }
    const ua = req.headers['user-agent'];
    req.scim = { accountId, ip, userAgent: typeof ua === 'string' ? ua : undefined };
    return true;
  }
}

/** Every SCIM response — errors included — is `application/scim+json` with an RFC 7644 error body. */
@Catch()
export class ScimExceptionFilter implements ExceptionFilter {
  catch(exception: unknown, host: ArgumentsHost): void {
    const res = host.switchToHttp().getResponse<Response>();
    let status = 500;
    let body: Record<string, unknown> = { schemas: [SCHEMA_ERROR], status: '500', detail: 'Internal error' };
    if (exception instanceof HttpException) {
      status = exception.getStatus();
      const r = exception.getResponse();
      if (typeof r === 'object' && r && 'schemas' in r) body = r as Record<string, unknown>;
      else {
        const msg = typeof r === 'string' ? r : (r as { message?: unknown }).message;
        body = { schemas: [SCHEMA_ERROR], status: String(status), detail: Array.isArray(msg) ? msg.join('; ') : String(msg ?? exception.message) };
      }
    }
    res.status(status).type('application/scim+json').send(JSON.stringify(body));
  }
}

@Injectable()
class ScimContentType implements NestInterceptor {
  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    context.switchToHttp().getResponse<Response>().type('application/scim+json');
    return next.handle();
  }
}

const SP_CONFIG = {
  schemas: ['urn:ietf:params:scim:schemas:core:2.0:ServiceProviderConfig'],
  documentationUri: 'https://github.com/dayflow/docs/api/security.md',
  patch: { supported: true },
  bulk: { supported: false, maxOperations: 0, maxPayloadSize: 0 },
  filter: { supported: true, maxResults: 200 },
  changePassword: { supported: false },
  sort: { supported: false },
  etag: { supported: false },
  authenticationSchemes: [
    { type: 'oauthbearertoken', name: 'OAuth Bearer Token', description: 'Per-account SCIM token from Admin › Security › Provisioning', primary: true },
  ],
  meta: { resourceType: 'ServiceProviderConfig' },
};

const RESOURCE_TYPES = [
  { schemas: ['urn:ietf:params:scim:schemas:core:2.0:ResourceType'], id: 'User', name: 'User', endpoint: '/Users', schema: SCHEMA_USER, meta: { resourceType: 'ResourceType' } },
  { schemas: ['urn:ietf:params:scim:schemas:core:2.0:ResourceType'], id: 'Group', name: 'Group', endpoint: '/Groups', schema: SCHEMA_GROUP, meta: { resourceType: 'ResourceType' } },
];

const attr = (name: string, type = 'string', extra: Record<string, unknown> = {}) => ({
  name,
  type,
  multiValued: false,
  required: false,
  caseExact: false,
  mutability: 'readWrite',
  returned: 'default',
  uniqueness: 'none',
  ...extra,
});

const SCHEMAS = [
  {
    id: SCHEMA_USER,
    name: 'User',
    description: 'Account member',
    attributes: [
      attr('userName', 'string', { required: true, uniqueness: 'server' }),
      attr('name', 'complex', { subAttributes: [attr('formatted'), attr('givenName'), attr('familyName')] }),
      attr('displayName'),
      attr('emails', 'complex', { multiValued: true, subAttributes: [attr('value'), attr('type'), attr('primary', 'boolean')] }),
      attr('active', 'boolean'),
      attr('externalId'),
    ],
    meta: { resourceType: 'Schema' },
  },
  {
    id: SCHEMA_GROUP,
    name: 'Group',
    description: 'Team',
    attributes: [
      attr('displayName', 'string', { required: true }),
      attr('members', 'complex', { multiValued: true, subAttributes: [attr('value'), attr('display', 'string', { mutability: 'readOnly' })] }),
      attr('externalId'),
    ],
    meta: { resourceType: 'Schema' },
  },
];

function list(resources: unknown[]) {
  return { schemas: ['urn:ietf:params:scim:api:messages:2.0:ListResponse'], totalResults: resources.length, startIndex: 1, itemsPerPage: resources.length, Resources: resources };
}

const caller = (req: Request): ScimCaller => (req as ScimRequest).scim;

/** SCIM 2.0 service provider at `/v1/scim/v2` (RFC 7644). */
@ApiExcludeController()
@Controller('scim/v2')
@UseGuards(ScimAuthGuard)
@UseFilters(ScimExceptionFilter)
@UseInterceptors(ScimContentType)
export class ScimController {
  constructor(private readonly scim: ScimService) {}

  @Get('ServiceProviderConfig') spConfig() {
    return SP_CONFIG;
  }
  @Get('ResourceTypes') resourceTypes() {
    return list(RESOURCE_TYPES);
  }
  @Get('ResourceTypes/:id') resourceType(@Param('id') id: string) {
    const t = RESOURCE_TYPES.find((r) => r.id === id);
    if (!t) throw new HttpException({ schemas: [SCHEMA_ERROR], status: '404', detail: 'Unknown resource type' }, 404);
    return t;
  }
  @Get('Schemas') schemas() {
    return list(SCHEMAS);
  }
  @Get('Schemas/:id') schema(@Param('id') id: string) {
    const s = SCHEMAS.find((r) => r.id === id);
    if (!s) throw new HttpException({ schemas: [SCHEMA_ERROR], status: '404', detail: 'Unknown schema' }, 404);
    return s;
  }

  @Get('Users') listUsers(@Query() q: Record<string, string>, @Req() req: Request) {
    return this.scim.listUsers(caller(req), q);
  }
  @Post('Users') @HttpCode(201) createUser(@Body() body: Record<string, never>, @Req() req: Request) {
    return this.scim.createUser(caller(req), body);
  }
  @Get('Users/:id') getUser(@Param('id') id: string, @Req() req: Request) {
    return this.scim.getUser(caller(req), id);
  }
  @Put('Users/:id') replaceUser(@Param('id') id: string, @Body() body: Record<string, never>, @Req() req: Request) {
    return this.scim.replaceUser(caller(req), id, body);
  }
  @Patch('Users/:id') patchUser(@Param('id') id: string, @Body() body: Record<string, never>, @Req() req: Request) {
    return this.scim.patchUser(caller(req), id, body);
  }
  @Delete('Users/:id') @HttpCode(204) async deleteUser(@Param('id') id: string, @Req() req: Request): Promise<void> {
    await this.scim.deleteUser(caller(req), id);
  }

  @Get('Groups') listGroups(@Query() q: Record<string, string>, @Req() req: Request) {
    return this.scim.listGroups(caller(req), q);
  }
  @Post('Groups') @HttpCode(201) createGroup(@Body() body: Record<string, never>, @Req() req: Request) {
    return this.scim.createGroup(caller(req), body);
  }
  @Get('Groups/:id') getGroup(@Param('id') id: string, @Req() req: Request) {
    return this.scim.getGroup(caller(req), id);
  }
  @Put('Groups/:id') replaceGroup(@Param('id') id: string, @Body() body: Record<string, never>, @Req() req: Request) {
    return this.scim.replaceGroup(caller(req), id, body);
  }
  @Patch('Groups/:id') patchGroup(@Param('id') id: string, @Body() body: Record<string, never>, @Req() req: Request) {
    return this.scim.patchGroup(caller(req), id, body);
  }
  @Delete('Groups/:id') @HttpCode(204) async deleteGroup(@Param('id') id: string, @Req() req: Request): Promise<void> {
    await this.scim.deleteGroup(caller(req), id);
  }
}

@ApiTags('scim')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('admin/scim')
export class ScimAdminController {
  constructor(private readonly scim: ScimService) {}

  @Get('token')
  @ApiOperation({ summary: 'SCIM base URL and whether a token is active (admins only)' })
  status(@CurrentAuth() auth: AuthContext) {
    return this.scim.tokenStatus(auth);
  }

  @Post('token')
  @ApiOperation({ summary: 'Create or rotate the SCIM bearer token; the raw token is returned once (admins only)' })
  rotate(@CurrentAuth() auth: AuthContext) {
    return this.scim.rotateToken(auth);
  }

  @Delete('token')
  @HttpCode(204)
  @ApiOperation({ summary: 'Revoke the SCIM token (admins only)' })
  async revoke(@CurrentAuth() auth: AuthContext): Promise<void> {
    await this.scim.revokeToken(auth);
  }
}
