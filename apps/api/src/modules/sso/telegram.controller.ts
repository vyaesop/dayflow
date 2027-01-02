import { Body, Controller, Get, HttpCode, Post, Query, Res } from '@nestjs/common';
import { ApiOperation, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { IsOptional, IsString, Matches, MaxLength, MinLength } from 'class-validator';
import type { Response } from 'express';
import { RlsBypass } from '../../db/rls-bypass';
import { finishBrowserLogin } from './sso.controller';
import { TelegramLoginService } from './telegram-login.service';

export class TelegramStartDto {
  @ApiProperty({ description: 'base64url(SHA-256(codeVerifier)); exchange requires the verifier' })
  @Matches(/^[A-Za-z0-9_-]{43}$/, { message: 'clientChallenge must be a base64url SHA-256 (43 characters)' })
  clientChallenge!: string;

  @ApiPropertyOptional({
    description: 'Where the browser lands afterwards: dayflow:///telegram/callback (default) or <web app origin>/#/telegram/callback',
  })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  returnTo?: string;
}

export class TelegramExchangeDto {
  @ApiProperty({ description: 'The one-time code from the return URL' })
  @IsString()
  @MinLength(20)
  @MaxLength(200)
  code!: string;

  @ApiProperty()
  @IsString()
  @MinLength(20)
  @MaxLength(200)
  codeVerifier!: string;
}

@ApiTags('auth')
@Controller('auth')
export class TelegramLoginController {
  constructor(private readonly telegram: TelegramLoginService) {}

  @Get('providers')
  @ApiOperation({ summary: 'Sign-in methods this server offers besides email' })
  providers(): { telegram: boolean } {
    return { telegram: this.telegram.enabled };
  }

  @Post('telegram/start')
  @RlsBypass('auth.telegram')
  @HttpCode(200)
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @ApiOperation({ summary: 'Begin "Continue with Telegram"; returns the Telegram URL to open' })
  start(@Body() dto: TelegramStartDto) {
    return this.telegram.start(dto);
  }

  @Get('telegram/callback')
  @RlsBypass('auth.telegram')
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiOperation({ summary: 'Telegram redirect URI (browser). Redirects to the app return URL with ?code=… or ?error=…' })
  async callback(@Query() query: Record<string, unknown>, @Res() res: Response): Promise<void> {
    await finishBrowserLogin(res, () => this.telegram.callback(query));
  }

  @Post('telegram/exchange')
  @RlsBypass('auth.telegram')
  @HttpCode(200)
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @ApiOperation({ summary: 'Trade the one-time code for the account picker payload, or a linkToken when the email is not known yet' })
  exchange(@Body() dto: TelegramExchangeDto) {
    return this.telegram.exchange(dto);
  }
}
