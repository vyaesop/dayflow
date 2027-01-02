import {
  BadRequestException,
  Body,
  Controller,
  Delete,
  ForbiddenException,
  Get,
  HttpCode,
  Inject,
  NotFoundException,
  Param,
  ParseUUIDPipe,
  Post,
  Put,
  Query,
  Res,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsDateString,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';
import { and, eq } from 'drizzle-orm';
import * as argon2 from 'argon2';
import type { Response } from 'express';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { Database, DRIZZLE } from '../../db/db.module';
import { accountMembers, users } from '../../db/schema';
import { AuditService, type AuditQuery } from './audit.service';
import { toCsv } from './csv';
import { MfaService } from './mfa.service';
import { SecurityPolicyService } from './security-policy.service';
import { SessionRegistry } from './session-registry.service';

export class AuditQueryDto {
  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  actorUserId?: string;

  @ApiPropertyOptional({ description: 'Comma list of action names; a trailing * matches a prefix (auth.*)' })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  action?: string;

  @ApiPropertyOptional({ description: 'ISO date-time, inclusive' })
  @IsOptional()
  @IsDateString()
  from?: string;

  @ApiPropertyOptional({ description: 'ISO date-time, inclusive' })
  @IsOptional()
  @IsDateString()
  to?: string;

  @ApiPropertyOptional({ description: 'nextCursor from the previous page' })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  cursor?: number;

  @ApiPropertyOptional({ default: 50, maximum: 200 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(200)
  limit?: number;
}

export class UpdateSecurityPolicyDto {
  @ApiPropertyOptional({ description: 'Require a TOTP second factor for password logins into this account' })
  @IsOptional()
  @IsBoolean()
  require2fa?: boolean;

  @ApiPropertyOptional({ type: [String], description: 'CIDR blocks or addresses (IPv4/IPv6); [] removes the restriction' })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(200)
  @IsString({ each: true })
  @MaxLength(64, { each: true })
  ipAllowlist?: string[];
}

export class MfaCodeDto {
  @ApiProperty({ description: '6-digit TOTP code (or a recovery code where accepted)' })
  @IsString()
  @MinLength(6)
  @MaxLength(32)
  code!: string;
}

export class DisableMfaDto {
  @ApiPropertyOptional({ description: 'Current password' })
  @IsOptional()
  @IsString()
  @MaxLength(128)
  password?: string;

  @ApiPropertyOptional({ description: 'A TOTP or recovery code' })
  @IsOptional()
  @IsString()
  @MaxLength(32)
  code?: string;
}

function toQuery(dto: AuditQueryDto): AuditQuery {
  return {
    actorUserId: dto.actorUserId,
    actions: dto.action
      ?.split(',')
      .map((a) => a.trim())
      .filter(Boolean),
    from: dto.from ? new Date(dto.from) : undefined,
    to: dto.to ? new Date(dto.to) : undefined,
    cursor: dto.cursor,
    limit: dto.limit,
  };
}

@ApiTags('security')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller()
export class SecurityController {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly audit: AuditService,
    private readonly policy: SecurityPolicyService,
    private readonly sessions: SessionRegistry,
    private readonly mfa: MfaService,
  ) {}

  // ------------------------------------------------------------------ audit

  @Get('admin/audit-log')
  @ApiOperation({ summary: 'Security audit log, newest first, keyset-paginated (admins only)' })
  listAudit(@CurrentAuth() auth: AuthContext, @Query() dto: AuditQueryDto) {
    return this.audit.list(auth, toQuery(dto));
  }

  @Get('admin/audit-log/export.csv')
  @Throttle({ default: { limit: 5, ttl: 60_000 } })
  @ApiOperation({ summary: 'CSV export of the audit log with the same filters (admins only, max 100k rows)' })
  async exportAudit(@CurrentAuth() auth: AuthContext, @Query() dto: AuditQueryDto, @Res() res: Response): Promise<void> {
    if (auth.role !== 'admin') throw new ForbiddenException('Only account admins can export the audit log');
    const query = toQuery(dto);
    await this.audit.record(auth, { action: 'export.audit_log_csv', targetType: 'account', targetId: auth.accountId, metadata: { filters: dto } });
    res.setHeader('Content-Type', 'text/csv; charset=utf-8');
    res.setHeader('Content-Disposition', `attachment; filename="audit-log-${new Date().toISOString().slice(0, 10)}.csv"`);
    const header = ['id', 'created_at', 'action', 'actor_type', 'actor_user_id', 'target_type', 'target_id', 'ip', 'user_agent', 'request_id', 'metadata'];
    res.write(toCsv([header]));
    let batch: string[][] = [];
    for await (const e of this.audit.iterate(auth, { ...query, limit: undefined })) {
      batch.push([
        String(e.id),
        e.createdAt,
        e.action,
        e.actorType,
        e.actorUserId ?? '',
        e.targetType ?? '',
        e.targetId ?? '',
        e.ip ?? '',
        e.userAgent ?? '',
        e.requestId ?? '',
        JSON.stringify(e.metadata),
      ]);
      if (batch.length >= 500) {
        res.write(toCsv(batch));
        batch = [];
      }
    }
    if (batch.length) res.write(toCsv(batch));
    res.end();
  }

  // ----------------------------------------------------------------- policy

  @Get('admin/security/policy')
  @ApiOperation({ summary: 'Account security policy: require-2FA and IP allowlist (admins only)' })
  getPolicy(@CurrentAuth() auth: AuthContext) {
    return this.policy.get(auth);
  }

  @Put('admin/security/policy')
  @ApiOperation({ summary: 'Update the security policy; refuses an allowlist that excludes your own address (admins only)' })
  updatePolicy(@CurrentAuth() auth: AuthContext, @Body() dto: UpdateSecurityPolicyDto) {
    return this.policy.update(auth, dto);
  }

  // --------------------------------------------------------------- sessions

  @Get('me/sessions')
  @ApiOperation({ summary: 'My active sessions across devices (current one flagged)' })
  listSessions(@CurrentAuth() auth: AuthContext) {
    return this.sessions.listActive(auth.userId, auth.sessionId);
  }

  @Delete('me/sessions/:id')
  @HttpCode(204)
  @ApiOperation({ summary: 'Sign out one of my sessions' })
  async revokeSession(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    await this.sessions.assertOwned(auth.userId, id);
    await this.sessions.revoke(id, 'user');
    await this.audit.record(auth, { action: 'session.revoked', targetType: 'session', targetId: id, metadata: { current: id === auth.sessionId } });
  }

  @Post('me/sessions/revoke-others')
  @ApiOperation({ summary: 'Sign out every session except this one' })
  async revokeOthers(@CurrentAuth() auth: AuthContext): Promise<{ revoked: number }> {
    const revoked = await this.sessions.revokeForUser(auth.userId, { exceptId: auth.sessionId, reason: 'user_revoked_others' });
    await this.audit.record(auth, { action: 'session.revoked_others', targetType: 'user', targetId: auth.userId, metadata: { revoked } });
    return { revoked };
  }

  @Get('admin/sessions')
  @ApiOperation({ summary: "Active sessions of this account's members, newest activity first (admins only)" })
  adminSessions(@CurrentAuth() auth: AuthContext) {
    if (auth.role !== 'admin') throw new ForbiddenException('Only account admins can list sessions');
    return this.sessions.listForAccount(auth.accountId, auth.sessionId);
  }

  @Delete('admin/sessions/:id')
  @HttpCode(204)
  @ApiOperation({ summary: 'Sign out one session of this account (admins only)' })
  async adminRevokeOne(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    if (auth.role !== 'admin') throw new ForbiddenException('Only account admins can revoke sessions');
    const owner = await this.sessions.accountOf(id);
    if (owner.accountId !== auth.accountId) throw new NotFoundException('Session not found');
    await this.sessions.revoke(id, 'admin');
    await this.audit.record(auth, { action: 'session.revoked_by_admin', targetType: 'session', targetId: id, metadata: { userId: owner.userId } });
  }

  @Post('admin/members/:userId/sessions/revoke')
  @ApiOperation({ summary: "Sign a member out of this account on every device (admins only)" })
  async adminRevoke(
    @CurrentAuth() auth: AuthContext,
    @Param('userId', ParseUUIDPipe) userId: string,
  ): Promise<{ revoked: number }> {
    if (auth.role !== 'admin') throw new ForbiddenException('Only account admins can revoke member sessions');
    const [member] = await this.db
      .select({ id: accountMembers.id })
      .from(accountMembers)
      .where(and(eq(accountMembers.accountId, auth.accountId), eq(accountMembers.userId, userId)))
      .limit(1);
    if (!member) throw new NotFoundException('Member not found');
    const revoked = await this.sessions.revokeForUser(userId, {
      accountId: auth.accountId,
      exceptId: userId === auth.userId ? auth.sessionId : undefined,
      reason: 'admin',
    });
    await this.audit.record(auth, { action: 'session.revoked_by_admin', targetType: 'user', targetId: userId, metadata: { revoked } });
    return { revoked };
  }

  // -------------------------------------------------------------------- 2FA

  @Get('me/2fa')
  @ApiOperation({ summary: 'Two-factor status' })
  mfaStatus(@CurrentAuth() auth: AuthContext) {
    return this.mfa.status(auth.userId);
  }

  @Post('me/2fa/enroll')
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiOperation({ summary: 'Start TOTP setup: returns the secret and an otpauth:// URI for a QR code' })
  enroll(@CurrentAuth() auth: AuthContext) {
    return this.mfa.startEnrollment(auth.userId);
  }

  @Post('me/2fa/enable')
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiOperation({ summary: 'Confirm setup with a code; returns 10 one-time recovery codes (shown once)' })
  async enable(@CurrentAuth() auth: AuthContext, @Body() dto: MfaCodeDto) {
    const result = await this.mfa.confirmEnrollment(auth.userId, dto.code);
    await this.audit.record(auth, { action: 'auth.2fa.enabled', targetType: 'user', targetId: auth.userId });
    return result;
  }

  @Post('me/2fa/disable')
  @HttpCode(204)
  @Throttle({ default: { limit: 5, ttl: 60_000 } })
  @ApiOperation({ summary: 'Turn 2FA off; needs the current password or a TOTP/recovery code' })
  async disable(@CurrentAuth() auth: AuthContext, @Body() dto: DisableMfaDto): Promise<void> {
    if (!(await this.mfa.isEnabled(auth.userId))) {
      throw new BadRequestException({ code: '2fa_not_enabled', message: 'Two-factor authentication is not on.' });
    }
    if (dto.code) {
      await this.mfa.verify(auth.userId, dto.code);
    } else if (dto.password) {
      const [user] = await this.db.select({ passwordHash: users.passwordHash }).from(users).where(eq(users.id, auth.userId)).limit(1);
      if (!user?.passwordHash || !(await argon2.verify(user.passwordHash, dto.password))) {
        throw new BadRequestException({ code: 'invalid_password', message: 'Current password is incorrect.' });
      }
    } else {
      throw new BadRequestException({ code: 'confirmation_required', message: 'Enter your password or a code to turn off 2FA.' });
    }
    await this.mfa.disable(auth.userId);
    await this.audit.record(auth, { action: 'auth.2fa.disabled', targetType: 'user', targetId: auth.userId, metadata: { via: dto.code ? 'code' : 'password' } });
  }

  @Post('me/2fa/recovery-codes')
  @HttpCode(200)
  @Throttle({ default: { limit: 5, ttl: 60_000 } })
  @ApiOperation({ summary: 'Replace the recovery codes (needs a current TOTP or recovery code)' })
  async regenerate(@CurrentAuth() auth: AuthContext, @Body() dto: MfaCodeDto) {
    await this.mfa.verify(auth.userId, dto.code);
    const result = await this.mfa.regenerateRecoveryCodes(auth.userId);
    await this.audit.record(auth, { action: 'auth.2fa.recovery_codes_regenerated', targetType: 'user', targetId: auth.userId });
    return result;
  }
}
