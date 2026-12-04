import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Post,
  Res,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { RlsBypass } from '../../db/rls-bypass';
import { FileInterceptor } from '@nestjs/platform-express';
import { IdempotencyInterceptor } from '../idempotency/idempotency.interceptor';
import { IdempotencyInterceptor } from '../idempotency/idempotency.interceptor';
import { ApiBearerAuth, ApiBody, ApiConsumes, ApiOperation, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { IsInt, IsNotEmpty, IsOptional, IsString, IsUUID, Matches, Max, MaxLength, Min } from 'class-validator';
import type { Response } from 'express';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { ApiTokenScope } from '../../common/api-scopes';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { FilesService, MAX_UPLOAD_BYTES } from './files.service';

export class UploadTargetDto {
  @ApiPropertyOptional({ description: 'Attach to this item' })
  @IsOptional()
  @IsUUID()
  itemId?: string;

  @ApiPropertyOptional({ description: 'Attach to this update' })
  @IsOptional()
  @IsUUID()
  updateId?: string;

  @ApiPropertyOptional({ description: 'With itemId: put the file in this Files column cell' })
  @IsOptional()
  @IsUUID()
  columnId?: string;
}

export class DirectUploadDto extends UploadTargetDto {
  @ApiProperty({ example: 'spec.pdf' })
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

export class FinalizeUploadDto {
  @ApiProperty()
  @IsString()
  @IsNotEmpty()
  uploadToken!: string;
}

@ApiTags('files')
@ApiTokenScope({ read: 'boards:read', write: 'boards:write' })
@Controller()
export class FilesController {
  constructor(private readonly files: FilesService) {}

  @Post('files')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  // The multer limit rejects oversized bodies during streaming, before they
  // are buffered in memory; the service's own size check is a backstop.
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: MAX_UPLOAD_BYTES, files: 1 } }), IdempotencyInterceptor)
  @ApiConsumes('multipart/form-data')
  @ApiBody({
    schema: {
      type: 'object',
      properties: {
        file: { type: 'string', format: 'binary' },
        itemId: { type: 'string', format: 'uuid' },
        updateId: { type: 'string', format: 'uuid' },
        columnId: { type: 'string', format: 'uuid' },
      },
    },
  })
  @ApiOperation({ summary: 'Upload a file (multipart), optionally attached to an item or update' })
  upload(
    @CurrentAuth() auth: AuthContext,
    @UploadedFile() file: Express.Multer.File,
    @Body() target: UploadTargetDto,
  ) {
    return this.files.upload(auth, file, target);
  }

  @Get('items/:id/files')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Files attached to an item (directly or via its updates)' })
  listForItem(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.files.listForItem(auth, id);
  }

  @Delete('files/:id')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Delete a file (uploader or admin)' })
  remove(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.files.remove(auth, id);
  }

  @Post('files/uploads')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiOperation({
    summary: 'Start a direct-to-bucket upload (S3 storage only)',
    description:
      'Returns a presigned PUT URL and an uploadToken. PUT the bytes with the returned headers, then call ' +
      'POST /files/uploads/finalize. 404 when the server stores files itself — use multipart POST /files instead.',
  })
  createDirectUpload(@CurrentAuth() auth: AuthContext, @Body() body: DirectUploadDto) {
    return this.files.createDirectUpload(auth, body);
  }

  @Post('files/uploads/finalize')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Verify a direct upload (size and type) and attach it' })
  finalizeDirectUpload(@CurrentAuth() auth: AuthContext, @Body() body: FinalizeUploadDto) {
    return this.files.finalizeDirectUpload(auth, body.uploadToken);
  }

  /**
   * Serves file bytes. Unauthenticated by design: image widgets cannot attach
   * a bearer token, so access control is the unguessable UUID.
   *
   * Local storage streams the bytes; S3 storage answers with a 302 to a
   * presigned GET that expires in minutes and whose response headers are
   * fixed by the same policy. Content is never trusted: only allowlisted
   * image types render inline, everything else downloads as an opaque
   * attachment (see files.policy.ts).
   */
  @Get('files/:id/content')
  @RlsBypass('files.capability-url')
  @ApiOperation({ summary: 'File bytes (unauthenticated, unguessable-id access); may redirect to object storage' })
  async content(@Param('id', ParseUUIDPipe) id: string, @Res() res: Response) {
    const content = await this.files.content(id);
    res.setHeader('X-Content-Type-Options', 'nosniff');
    if (content.kind === 'redirect') {
      // The redirect itself must not outlive the presigned URL it points at.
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
}
