import { Body, Controller, Delete, Get, Param, Patch, Post, UploadedFile, UseGuards, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { ApiBearerAuth, ApiBody, ApiConsumes, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { ApiTokenScope } from '../../common/api-scopes';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { MAX_UPLOAD_BYTES } from '../files/files.service';
import { SettingsService } from './settings.service';

@ApiTags('settings')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('account/settings')
export class SettingsController {
  constructor(private readonly settings: SettingsService) {}

  @Get()
  @ApiTokenScope('account:read')
  @ApiOperation({ summary: "Organisation settings resolved for the caller (org defaults + the caller's overrides)" })
  get(@CurrentAuth() auth: AuthContext) {
    return this.settings.get(auth);
  }

  @Patch()
  @ApiTokenScope('admin')
  @ApiOperation({ summary: 'Change organisation settings (admins only; partial, audit-logged)' })
  @ApiBody({ schema: { type: 'object', description: 'Any of branding, terminology, locale, features — see docs/api/settings.md' } })
  update(@CurrentAuth() auth: AuthContext, @Body() body: unknown) {
    return this.settings.update(auth, body);
  }

  @Post('logo')
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: MAX_UPLOAD_BYTES, files: 1 } }))
  @ApiConsumes('multipart/form-data')
  @ApiBody({ schema: { type: 'object', properties: { file: { type: 'string', format: 'binary' } } } })
  @ApiOperation({ summary: 'Upload the organisation logo (admins only; PNG, JPEG, GIF or WebP)' })
  uploadLogo(@CurrentAuth() auth: AuthContext, @UploadedFile() file: Express.Multer.File) {
    return this.settings.uploadLogo(auth, file);
  }

  @Delete('logo')
  @ApiOperation({ summary: 'Remove the organisation logo (admins only)' })
  removeLogo(@CurrentAuth() auth: AuthContext) {
    return this.settings.removeLogo(auth);
  }
}

/** What a login screen may show before anyone signs in. */
@ApiTags('settings')
@Controller('public/accounts')
export class PublicBrandingController {
  constructor(private readonly settings: SettingsService) {}

  @Get(':slug/branding')
  @Throttle({ default: { limit: 60, ttl: 60_000 } })
  @ApiOperation({ summary: 'Login-screen branding of an organisation by slug (unauthenticated)' })
  branding(@Param('slug') slug: string) {
    return this.settings.publicBranding(slug.slice(0, 100));
  }
}
