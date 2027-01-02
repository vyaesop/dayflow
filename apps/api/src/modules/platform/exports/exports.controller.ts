import { Body, Controller, Get, Param, ParseUUIDPipe, Post, Query, Res, UseGuards } from '@nestjs/common';
import { RequiresFeature } from '../../settings/feature.guard';
import { ApiBearerAuth, ApiOperation, ApiPropertyOptional, ApiQuery, ApiTags } from '@nestjs/swagger';
import { IsBoolean, IsIn, IsOptional, IsUUID } from 'class-validator';
import type { Response } from 'express';
import { ApiTokenScope } from '../../../common/api-scopes';
import type { AuthContext } from '../../../common/auth-context';
import { CurrentAuth } from '../../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../../common/jwt-auth.guard';
import { XlsxExportService } from './xlsx-export.service';

export class RequestExportDto {
  @ApiPropertyOptional({ enum: ['xlsx'] })
  @IsOptional()
  @IsIn(['xlsx'])
  format?: 'xlsx';

  @ApiPropertyOptional({ description: 'Apply this saved view’s filters, sort and visible columns' })
  @IsOptional()
  @IsUUID()
  viewId?: string;

  @ApiPropertyOptional({ description: 'Add an "Updates" sheet with every update on the exported items' })
  @IsOptional()
  @IsBoolean()
  includeUpdates?: boolean;
}

const XLSX_MIME = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/** Exports are reads: `boards:read` is enough. */
@ApiTags('import & export')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@ApiTokenScope('boards:read')
@RequiresFeature('import_export')
@Controller()
export class BoardExportsController {
  constructor(private readonly exporter: XlsxExportService) {}

  @Get('boards/:id/export.xlsx')
  @ApiOperation({ summary: 'Download the board as Excel now (boards up to EXPORT_SYNC_MAX_ITEMS items; 413 otherwise)' })
  @ApiQuery({ name: 'viewId', required: false })
  @ApiQuery({ name: 'includeUpdates', required: false })
  async exportNow(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Res() res: Response,
    @Query('viewId', new ParseUUIDPipe({ optional: true })) viewId?: string,
    @Query('includeUpdates') includeUpdates?: string,
  ) {
    const { fileName, buffer } = await this.exporter.exportNow(auth, id, { viewId, includeUpdates: includeUpdates === 'true' });
    res.setHeader('Content-Type', XLSX_MIME);
    res.setHeader('Content-Disposition', `attachment; filename="${fileName}"`);
    res.setHeader('Cache-Control', 'private, no-store');
    res.send(buffer);
  }

  @Post('boards/:id/exports')
  @ApiOperation({ summary: 'Start a background Excel export; poll GET /exports/:id, then download' })
  request(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: RequestExportDto) {
    return this.exporter.request(auth, id, dto);
  }

  @Get('exports')
  @ApiOperation({ summary: 'Your recent exports' })
  @ApiQuery({ name: 'boardId', required: false })
  list(@CurrentAuth() auth: AuthContext, @Query('boardId', new ParseUUIDPipe({ optional: true })) boardId?: string) {
    return this.exporter.list(auth, boardId);
  }

  @Get('exports/:id')
  @ApiOperation({ summary: 'Export status' })
  get(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.exporter.get(auth, id);
  }

  @Get('exports/:id/download')
  @ApiOperation({ summary: 'The produced file (302 to object storage, or the bytes)' })
  async download(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Res() res: Response) {
    const result = await this.exporter.download(auth, id);
    res.setHeader('Cache-Control', 'private, no-store');
    if (result.kind === 'redirect') {
      res.redirect(302, result.url);
      return;
    }
    res.setHeader('Content-Type', XLSX_MIME);
    res.setHeader('Content-Disposition', `attachment; filename="${result.fileName}"`);
    result.stream.on('error', () => res.destroy());
    result.stream.pipe(res);
  }
}
