import { Body, Controller, Get, Param, ParseUUIDPipe, Post, Query, Res, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import type { Response } from 'express';
import { ApiTokenScope } from '../../common/api-scopes';
import type { AuthContext } from '../../common/auth-context';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import { RequiresFeature } from '../settings/feature.guard';
import { MapsService } from './maps.service';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const uuidOrUndefined = (v: unknown) => (typeof v === 'string' && UUID.test(v) ? v : undefined);

/** GeoJSON import/export of a board's geography column (docs/api/maps.md). */
@ApiTags('maps')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@RequiresFeature('maps')
@ApiTokenScope({ read: 'boards:read', write: 'boards:write' })
@Controller()
export class MapsController {
  constructor(private readonly maps: MapsService) {}

  @Get('boards/:id/geojson')
  @ApiOperation({ summary: 'Items with a geography value as a GeoJSON FeatureCollection (properties = columns)' })
  @ApiQuery({ name: 'columnId', required: false, description: 'Geography column (default: the first one)' })
  @ApiQuery({ name: 'viewId', required: false, description: 'Apply this view\'s filters and hidden columns' })
  async export(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) boardId: string,
    @Query('columnId') columnId: string | undefined,
    @Query('viewId') viewId: string | undefined,
    @Res() res: Response,
  ): Promise<void> {
    const collection = await this.maps.exportGeoJson(auth, boardId, { columnId: uuidOrUndefined(columnId), viewId: uuidOrUndefined(viewId) });
    res.type('application/geo+json').send(JSON.stringify(collection));
  }

  @Post('boards/:id/geojson')
  @ApiOperation({ summary: 'Create one item per GeoJSON Feature; properties map to columns by title' })
  import(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) boardId: string, @Body() body: Record<string, unknown>) {
    return this.maps.importGeoJson(auth, boardId, {
      ...(body as object),
      columnId: uuidOrUndefined(body.columnId),
      groupId: uuidOrUndefined(body.groupId),
      nameProperty: typeof body.nameProperty === 'string' ? body.nameProperty : undefined,
    });
  }
}
