import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { RequiresFeature } from '../../settings/feature.guard';
import { FileInterceptor } from '@nestjs/platform-express';
import { ApiBearerAuth, ApiBody, ApiConsumes, ApiOperation, ApiProperty, ApiPropertyOptional, ApiQuery, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { IsArray, IsIn, IsInt, IsObject, IsOptional, IsString, Min } from 'class-validator';
import { ApiTokenScope } from '../../../common/api-scopes';
import type { AuthContext } from '../../../common/auth-context';
import { CurrentAuth } from '../../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../../common/jwt-auth.guard';
import { platformConfig } from '../platform-config';
import { ImportsService } from './imports.service';
import type { ColumnMapping, ImportMapping } from './mapping';

export class UploadImportDto {
  @ApiPropertyOptional({ enum: ['auto', 'csv', 'xlsx', 'jira', 'monday'], description: 'Default auto-detects from the file' })
  @IsOptional()
  @IsIn(['auto', 'csv', 'xlsx', 'jira', 'monday'])
  source?: string;
}

/**
 * The confirmed mapping. Column indexes refer to `preview.headers`
 * (and `preview.subitemHeaders` for `subitemColumns`). Deep validation
 * happens in the service (`validateMapping`).
 */
export class StartImportDto implements ImportMapping {
  @ApiProperty({ example: { newBoard: { name: 'Imported tasks' } }, description: '{ boardId } or { newBoard: { name, workspaceId?, type? } }' })
  @IsObject()
  target!: ImportMapping['target'];

  @ApiProperty()
  @IsInt()
  @Min(0)
  nameColumn!: number;

  @ApiPropertyOptional({ type: [Number] })
  @IsOptional()
  @IsArray()
  @IsInt({ each: true })
  groupColumns?: number[];

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  defaultGroup?: string;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @IsInt()
  parentColumn?: number | null;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @IsInt()
  keyColumn?: number | null;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @IsObject()
  subitemFilter?: { column: number; values: string[] } | null;

  @ApiPropertyOptional({ enum: ['auto', 'DMY', 'MDY'] })
  @IsOptional()
  @IsIn(['auto', 'DMY', 'MDY'])
  dateOrder?: 'auto' | 'DMY' | 'MDY';

  @ApiProperty({ description: '[{ index, action: create|map|skip, type?, title?, columnId?, mergeIndexes?, valueMap? }]' })
  @IsArray()
  @IsObject({ each: true })
  columns!: ColumnMapping[];

  @ApiPropertyOptional()
  @IsOptional()
  @IsArray()
  @IsObject({ each: true })
  subitemColumns?: ColumnMapping[];

  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  @Min(0)
  subitemNameColumn?: number;
}

@ApiTags('import & export')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@ApiTokenScope('boards:write')
@RequiresFeature('import_export')
@Controller('imports')
export class ImportsController {
  constructor(private readonly imports: ImportsService) {}

  @Post()
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: platformConfig().IMPORT_MAX_BYTES, files: 1 } }))
  @ApiConsumes('multipart/form-data')
  @ApiBody({
    schema: {
      type: 'object',
      properties: { file: { type: 'string', format: 'binary' }, source: { type: 'string', enum: ['auto', 'csv', 'xlsx', 'jira', 'monday'] } },
    },
  })
  @ApiOperation({ summary: 'Upload a CSV/XLSX file; returns the import with its preview (headers, samples, suggested mapping)' })
  upload(@CurrentAuth() auth: AuthContext, @UploadedFile() file: Express.Multer.File, @Body() dto: UploadImportDto) {
    return this.imports.upload(auth, file, dto.source);
  }

  @Get()
  @ApiOperation({ summary: 'Your 50 most recent imports' })
  list(@CurrentAuth() auth: AuthContext) {
    return this.imports.list(auth);
  }

  @Get(':id')
  @ApiOperation({ summary: 'Import status and progress (poll while queued/running); ?preview=true includes the preview' })
  @ApiQuery({ name: 'preview', required: false })
  get(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Query('preview') preview?: string) {
    return this.imports.get(auth, id, preview === 'true');
  }

  @Post(':id/start')
  @ApiOperation({ summary: 'Confirm the mapping and start the import job' })
  start(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: StartImportDto) {
    return this.imports.start(auth, id, dto);
  }

  @Delete(':id')
  @ApiOperation({ summary: 'Discard an import that is not running (deletes the uploaded file)' })
  cancel(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.imports.cancel(auth, id);
  }
}
