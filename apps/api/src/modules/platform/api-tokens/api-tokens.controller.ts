import { Body, Controller, Delete, Get, Param, ParseUUIDPipe, Post, Query, UseGuards } from '@nestjs/common';
import { RequiresFeature } from '../../settings/feature.guard';
import { ApiBearerAuth, ApiOperation, ApiProperty, ApiPropertyOptional, ApiQuery, ApiTags } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsIn,
  IsInt,
  IsISO8601,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';
import { API_SCOPE_DESCRIPTIONS, API_SCOPES } from '../../../common/api-scopes';
import type { AuthContext } from '../../../common/auth-context';
import { CurrentAuth } from '../../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../../common/jwt-auth.guard';
import { ApiTokensService } from './api-tokens.service';

export class CreateApiTokenDto {
  @ApiProperty({ example: 'CI sync' })
  @IsString()
  @MinLength(1)
  @MaxLength(100)
  name!: string;

  @ApiPropertyOptional({ enum: ['personal', 'account'], description: 'personal (dfp_, default) or account (dfa_, admins only)' })
  @IsOptional()
  @IsIn(['personal', 'account'])
  kind?: 'personal' | 'account';

  @ApiProperty({ isArray: true, enum: API_SCOPES })
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(API_SCOPES.length)
  @IsIn(API_SCOPES, { each: true })
  scopes!: string[];

  @ApiPropertyOptional({ description: 'Lifetime in days (1–3650); omit for a non-expiring token' })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(3650)
  expiresInDays?: number;

  @ApiPropertyOptional({ description: 'Absolute expiry (ISO 8601); alternative to expiresInDays' })
  @IsOptional()
  @IsISO8601()
  expiresAt?: string;

  @ApiPropertyOptional({ description: 'Lower this token’s sustained limit below the platform default' })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(100_000)
  rateLimitPerMinute?: number;

  @ApiPropertyOptional({ description: 'Lower this token’s burst below the platform default' })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(100_000)
  rateLimitBurst?: number;
}

/**
 * Token management. Session-only by design: no `@ApiTokenScope`, so a token
 * can never mint, list or revoke tokens.
 */
@ApiTags('api tokens')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@RequiresFeature('public_api')
@Controller('api-tokens')
export class ApiTokensController {
  constructor(private readonly tokens: ApiTokensService) {}

  @Get('scopes')
  @ApiOperation({ summary: 'The scopes a token can carry, with descriptions' })
  scopes() {
    return API_SCOPES.map((scope) => ({ scope, description: API_SCOPE_DESCRIPTIONS[scope], accountTokensOnly: scope === 'admin' }));
  }

  @Get()
  @ApiOperation({ summary: 'Your tokens; admins also see account tokens (and with all=true every member’s tokens)' })
  @ApiQuery({ name: 'all', required: false })
  list(@CurrentAuth() auth: AuthContext, @Query('all') all?: string) {
    return this.tokens.list(auth, { all: all === 'true' });
  }

  @Post()
  @ApiOperation({ summary: 'Create a token. The secret (`token`) is returned once and never again.' })
  create(@CurrentAuth() auth: AuthContext, @Body() dto: CreateApiTokenDto) {
    return this.tokens.create(auth, dto);
  }

  @Delete(':id')
  @ApiOperation({ summary: 'Revoke a token immediately (owner, or any token for admins)' })
  revoke(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.tokens.revoke(auth, id);
  }
}
