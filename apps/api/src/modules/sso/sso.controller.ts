import {
  Body,
  Controller,
  Delete,
  Get,
  Header,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Put,
  Query,
  Req,
  Res,
  UseGuards,
} from '@nestjs/common';
import { RlsBypass } from '../../db/rls-bypass';
import { RequiresFeature } from '../settings/feature.guard';
import { ApiBearerAuth, ApiOperation, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsEmail,
  IsIn,
  IsOptional,
  IsString,
  IsUrl,
  MaxLength,
  MinLength,
} from 'class-validator';
import type { Request, Response } from 'express';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { normalizeIp } from '../security/cidr';
import { SsoConfigService } from './sso-config.service';
import { appendParams, SsoLoginError, SsoLoginService } from './sso-login.service';

export class SsoStartDto {
  @ApiProperty({ example: 'ann@acme.com' })
  @IsEmail()
  email!: string;

  @ApiPropertyOptional({ description: 'Where the browser lands afterwards: dayflow://sso/callback (default) or an allowed web URL' })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  returnTo?: string;

  @ApiPropertyOptional({ description: 'base64url(SHA-256(codeVerifier)); when sent, /exchange requires the verifier' })
  @IsOptional()
  @IsString()
  @MaxLength(64)
  clientChallenge?: string;
}

export class SsoExchangeDto {
  @ApiProperty({ description: 'The one-time code from the return URL' })
  @IsString()
  @MinLength(20)
  @MaxLength(200)
  code!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(200)
  codeVerifier?: string;
}

export class UpsertSsoDto {
  @ApiProperty({ enum: ['oidc', 'saml'] })
  @IsIn(['oidc', 'saml'])
  protocol!: 'oidc' | 'saml';

  @ApiPropertyOptional() @IsOptional() @IsBoolean() enabled?: boolean;
  @ApiPropertyOptional({ description: 'Refuse password/OTP/Telegram logins for members (admins keep OTP break-glass)' })
  @IsOptional()
  @IsBoolean()
  enforce?: boolean;
  @ApiPropertyOptional() @IsOptional() @IsBoolean() jitProvisioning?: boolean;
  @ApiPropertyOptional({ enum: ['member', 'viewer', 'guest'] })
  @IsOptional()
  @IsIn(['member', 'viewer', 'guest'])
  defaultRole?: 'member' | 'viewer' | 'guest';

  @ApiPropertyOptional({ example: 'https://login.acme.com' })
  @IsOptional()
  @IsUrl({ require_tld: false, require_protocol: true, protocols: ['https', 'http'] })
  @MaxLength(500)
  oidcIssuer?: string;
  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(500) oidcClientId?: string;
  @ApiPropertyOptional({ description: 'Write-only; omitted = keep the stored secret' })
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  oidcClientSecret?: string;
  @ApiPropertyOptional({ example: 'openid email profile' }) @IsOptional() @IsString() @MaxLength(500) oidcScopes?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsUrl({ require_tld: false, require_protocol: true, protocols: ['https', 'http'] })
  @MaxLength(1000)
  samlMetadataUrl?: string;
  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(200_000) samlMetadataXml?: string;
  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(1000) samlIdpEntityId?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsUrl({ require_tld: false, require_protocol: true, protocols: ['https', 'http'] })
  @MaxLength(1000)
  samlSsoUrl?: string;
  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(5)
  @IsString({ each: true })
  @MaxLength(20_000, { each: true })
  samlCertificates?: string[];
}

export class AddDomainDto {
  @ApiProperty({ example: 'acme.com' })
  @IsString()
  @MaxLength(253)
  domain!: string;
}

function clientMeta(req: Request): { ip: string | null; userAgent?: string } {
  const ua = req.headers['user-agent'];
  return { ip: normalizeIp(req.ip ?? req.socket?.remoteAddress), userAgent: typeof ua === 'string' ? ua : undefined };
}

function errorPage(res: Response, message: string): void {
  const safe = message.replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c] as string);
  res
    .status(400)
    .type('html')
    .send(
      `<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Sign-in failed · Dayflow</title><body style="font-family:system-ui;max-width:32rem;margin:4rem auto;padding:0 1rem"><h1>Sign-in failed</h1><p>${safe}</p><p>Return to the Dayflow app and try again.</p></body>`,
    );
}

/** Ends a browser leg: redirects to the app with a code or an error, or shows a page when there is nowhere to go. */
export async function finishBrowserLogin(res: Response, run: () => Promise<string>): Promise<void> {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('Referrer-Policy', 'no-referrer');
  try {
    res.redirect(302, await run());
  } catch (err) {
    if (err instanceof SsoLoginError) {
      if (err.returnTo) {
        res.redirect(302, appendParams(err.returnTo, { error: err.code, error_description: err.message.slice(0, 300) }));
      } else {
        errorPage(res, err.message);
      }
      return;
    }
    throw err;
  }
}

/** Browser-facing ends of the SSO flow: redirects only, never tokens in URLs. */
@ApiTags('sso')
@Controller('auth/sso')
export class SsoLoginController {
  constructor(private readonly login: SsoLoginService) {}

  @Post('start')
  @RlsBypass('sso.login')
  @HttpCode(200)
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @ApiOperation({ summary: 'Look up SSO for an email; when its domain uses SSO, returns the IdP URL to open' })
  start(@Body() dto: SsoStartDto) {
    return this.login.start(dto);
  }

  @Get('oidc/callback')
  @RlsBypass('sso.login')
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiOperation({ summary: 'OIDC redirect URI (browser). Redirects to the app return URL with ?code=… or ?error=…' })
  async oidcCallback(@Query() query: Record<string, string>, @Res() res: Response): Promise<void> {
    await finishBrowserLogin(res, () => this.login.oidcCallback(query));
  }

  @Post('saml/:accountId/acs')
  @RlsBypass('sso.login')
  @HttpCode(302)
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiOperation({ summary: 'SAML Assertion Consumer Service (HTTP-POST binding)' })
  async samlAcs(
    @Param('accountId', ParseUUIDPipe) accountId: string,
    @Body() body: { SAMLResponse?: string; RelayState?: string },
    @Res() res: Response,
  ): Promise<void> {
    await finishBrowserLogin(res, () => this.login.samlAcs(accountId, body));
  }

  @Get('saml/:accountId/metadata')
  @RlsBypass('sso.metadata')
  @Header('Content-Type', 'application/samlmetadata+xml; charset=utf-8')
  @ApiOperation({ summary: 'SAML service-provider metadata for configuring the IdP' })
  metadata(@Param('accountId', ParseUUIDPipe) accountId: string) {
    return this.login.spMetadata(accountId);
  }

  @Post('exchange')
  @RlsBypass('sso.login')
  @HttpCode(200)
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @ApiOperation({ summary: 'Trade the one-time SSO code for a session (access + refresh tokens)' })
  exchange(@Body() dto: SsoExchangeDto, @Req() req: Request) {
    return this.login.exchange(dto, clientMeta(req));
  }

}

@ApiTags('sso')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@RequiresFeature('sso')
@Controller('admin/sso')
export class SsoAdminController {
  constructor(private readonly configs: SsoConfigService) {}

  @Get()
  @ApiOperation({ summary: 'SSO configuration, SP endpoints and domains (admins only; secrets are never returned)' })
  view(@CurrentAuth() auth: AuthContext) {
    return this.configs.view(auth);
  }

  @Put()
  @ApiOperation({ summary: 'Create or update the SSO connection (admins only)' })
  upsert(@CurrentAuth() auth: AuthContext, @Body() dto: UpsertSsoDto) {
    return this.configs.upsert(auth, dto);
  }

  @Delete()
  @HttpCode(204)
  @ApiOperation({ summary: 'Remove the SSO connection (admins only)' })
  async remove(@CurrentAuth() auth: AuthContext): Promise<void> {
    await this.configs.remove(auth);
  }

  @Post('domains')
  @ApiOperation({ summary: 'Claim an email domain; returns the DNS TXT record to publish (admins only)' })
  addDomain(@CurrentAuth() auth: AuthContext, @Body() dto: AddDomainDto) {
    return this.configs.addDomain(auth, dto.domain);
  }

  @Post('domains/:id/verify')
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiOperation({ summary: 'Check the DNS TXT record and mark the domain verified (admins only)' })
  verifyDomain(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.configs.verifyDomain(auth, id);
  }

  @Delete('domains/:id')
  @HttpCode(204)
  @ApiOperation({ summary: 'Remove a domain claim (admins only)' })
  async removeDomain(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    await this.configs.removeDomain(auth, id);
  }
}
