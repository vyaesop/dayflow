import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Res,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { IdempotencyInterceptor } from '../idempotency/idempotency.interceptor';
import { IdempotencyInterceptor } from '../idempotency/idempotency.interceptor';
import { ApiBearerAuth, ApiBody, ApiConsumes, ApiOperation, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { IsInt, IsNotEmpty, IsOptional, IsString, Matches, Max, MaxLength, Min } from 'class-validator';
import type { Response } from 'express';
import { ApiTokenScope } from '../../common/api-scopes';
import type { AuthContext } from '../../common/auth-context';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import { RlsBypass } from '../../db/rls-bypass';
import { MAX_CHANGE_NOTE } from './file-versions.logic';
import { FileVersionsService } from './file-versions.service';
import { MAX_UPLOAD_BYTES } from './files.policy';
import type { FileContent } from './files.service';

export class ChangeNoteDto {
  @ApiPropertyOptional({ description: 'What changed in this version', maxLength: MAX_CHANGE_NOTE, nullable: true })
  @IsOptional()
  @IsString()
  @MaxLength(MAX_CHANGE_NOTE)
  changeNote?: string | null;
}

export class DirectVersionUploadDto extends ChangeNoteDto {
  @ApiProperty({ example: 'plan-v3.pdf' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(255)
  fileName!: string;

  @ApiProperty({ example: 'application/pdf' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(255)
  mimeType!: string;

  @ApiProperty({ description: 'Exact byte size; verified against the bucket on finalize' })
  @IsInt()
  @Min(1)
  @Max(MAX_UPLOAD_BYTES)
  sizeBytes!: number;

  @ApiPropertyOptional({ description: 'Hex SHA-256 of the bytes; finalize rejects an upload that does not match' })
  @IsOptional()
  @Matches(/^[0-9a-fA-F]{64}$/)
  sha256?: string;
}

export class FinalizeVersionUploadDto {
  @ApiProperty()
  @IsString()
  @IsNotEmpty()
  uploadToken!: string;
}

/** Sends a version's bytes the same way GET /files/:id/content does. */
export function sendContent(content: FileContent, res: Response): void {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  if (content.kind === 'redirect') {
    res.setHeader('Cache-Control', 'private, no-store');
    res.redirect(302, content.url);
    return;
  }
  res.setHeader('Content-Type', content.headers.contentType);
  res.setHeader('Content-Disposition', content.headers.contentDisposition);
  res.setHeader('Cache-Control', content.headers.cacheControl);
  content.stream.on('error', () => res.destroy());
  content.stream.pipe(res);
}

@ApiTags('files')
@ApiTokenScope({ read: 'boards:read', write: 'boards:write' })
@Controller()
export class FileVersionsController {
  constructor(private readonly versions: FileVersionsService) {}

  @Get('files/:id/versions')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Version history of a file, newest first' })
  list(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.versions.list(auth, id);
  }

  @Post('files/:id/versions')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: MAX_UPLOAD_BYTES, files: 1 } }), IdempotencyInterceptor)
  @ApiConsumes('multipart/form-data')
  @ApiBody({
    schema: {
      type: 'object',
      properties: { file: { type: 'string', format: 'binary' }, changeNote: { type: 'string' } },
    },
  })
  @ApiOperation({ summary: 'Upload a new version (multipart); it becomes the current version' })
  upload(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @UploadedFile() file: Express.Multer.File,
    @Body() body: ChangeNoteDto,
  ) {
    return this.versions.upload(auth, id, file, body.changeNote);
  }

  @Post('files/:id/versions/uploads')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiOperation({ summary: 'Start a direct-to-bucket upload of a new version (S3 storage only)' })
  createDirectUpload(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() body: DirectVersionUploadDto) {
    return this.versions.createDirectUpload(auth, id, body);
  }

  @Post('files/:id/versions/uploads/finalize')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Verify a direct version upload (size, type, SHA-256) and make it current' })
  finalizeDirectUpload(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() body: FinalizeVersionUploadDto) {
    return this.versions.finalizeDirectUpload(auth, id, body.uploadToken);
  }

  @Patch('files/:id/versions/:versionId')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: "Set or edit a version's change note (its uploader, a board owner or an admin)" })
  updateNote(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('versionId', ParseUUIDPipe) versionId: string,
    @Body() body: ChangeNoteDto,
  ) {
    return this.versions.updateNote(auth, id, versionId, body.changeNote ?? null);
  }

  @Post('files/:id/versions/:versionId/restore')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Restore an older version as a new current version (history is kept)' })
  restore(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('versionId', ParseUUIDPipe) versionId: string,
    @Body() body: ChangeNoteDto,
  ) {
    return this.versions.restore(auth, id, versionId, body?.changeNote);
  }

  @Delete('files/:id/versions/:versionId')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Delete a non-current version (its uploader, a board owner or an admin; audited)' })
  deleteVersion(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('versionId', ParseUUIDPipe) versionId: string,
  ) {
    return this.versions.deleteVersion(auth, id, versionId);
  }

  @Post('files/:id/lock')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Check the file out: others cannot add versions until it is released or expires' })
  checkout(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.versions.checkout(auth, id);
  }

  @Delete('files/:id/lock')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Release the check-out (holder), or break it (board owner or admin; audited)' })
  release(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.versions.release(auth, id);
  }

  @Get('admin/storage-usage')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Stored file bytes in this account, counting every version (admins only)' })
  storageUsage(@CurrentAuth() auth: AuthContext) {
    return this.versions.storageUsage(auth);
  }

  /** Capability URL like GET /files/:id/content: unauthenticated, both unguessable ids must match. */
  @Get('files/:id/versions/:versionId/content')
  @RlsBypass('files.version-capability-url')
  @ApiOperation({ summary: 'Bytes of one version (unauthenticated, unguessable-id access); may redirect to object storage' })
  async content(
    @Param('id', ParseUUIDPipe) id: string,
    @Param('versionId', ParseUUIDPipe) versionId: string,
    @Res() res: Response,
  ) {
    sendContent(await this.versions.content(id, versionId), res);
  }
}
