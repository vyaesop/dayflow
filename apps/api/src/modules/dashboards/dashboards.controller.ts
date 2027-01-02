import { Body, Controller, Delete, Get, Param, ParseUUIDPipe, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { IsArray, IsBoolean, IsOptional, IsString, Matches, MaxLength, MinLength } from 'class-validator';
import { ApiTokenScope } from '../../common/api-scopes';
import type { AuthContext } from '../../common/auth-context';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import { DashboardsService } from './dashboards.service';

const WIDGETS_DOC =
  'Widgets in display order: {id, type: number|chart|battery|upcoming, title, boardIds, metric?: count|done|overdue|sum|average, columnIds?, groupBy?: status|person|board|group, chart?: bar|pie, size?: half|full}';

export class CreateDashboardDto {
  @ApiProperty({ example: 'Delivery overview' })
  @IsString()
  @Matches(/\S/, { message: 'name must not be blank' })
  @MinLength(1)
  @MaxLength(120)
  name!: string;

  @ApiPropertyOptional({ description: 'Visible to every non-guest member (default false: only you)' })
  @IsOptional()
  @IsBoolean()
  isShared?: boolean;

  @ApiPropertyOptional({ type: [Object], description: WIDGETS_DOC })
  @IsOptional()
  @IsArray()
  widgets?: unknown[];
}

export class UpdateDashboardDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Matches(/\S/, { message: 'name must not be blank' })
  @MaxLength(120)
  name?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  isShared?: boolean;

  @ApiPropertyOptional({ type: [Object], description: `Replaces the list. ${WIDGETS_DOC}` })
  @IsOptional()
  @IsArray()
  widgets?: unknown[];
}

export class DashboardDataQueryDto {
  @ApiPropertyOptional({ example: '2026-11-30', description: 'The viewer\'s day, for overdue and upcoming (default: UTC today)' })
  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}$/)
  today?: string;
}

@ApiTags('dashboards')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@ApiTokenScope({ read: 'boards:read', write: 'boards:write' })
@Controller('dashboards')
export class DashboardsController {
  constructor(private readonly dashboards: DashboardsService) {}

  @Get()
  @ApiOperation({ summary: 'Your dashboards and the ones shared with the organisation' })
  list(@CurrentAuth() auth: AuthContext) {
    return this.dashboards.list(auth);
  }

  @Post()
  @ApiOperation({ summary: 'Create a cross-board dashboard' })
  create(@CurrentAuth() auth: AuthContext, @Body() dto: CreateDashboardDto) {
    return this.dashboards.create(auth, dto);
  }

  @Get(':id')
  @ApiOperation({ summary: 'A dashboard\'s configuration' })
  get(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.dashboards.get(auth, id);
  }

  @Get(':id/data')
  @ApiOperation({ summary: 'The widgets\' numbers, counting only boards and columns the caller can see' })
  data(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Query() query: DashboardDataQueryDto) {
    return this.dashboards.data(auth, id, query.today);
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Rename, share or replace the widgets (owner, or an admin for shared dashboards)' })
  update(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateDashboardDto) {
    return this.dashboards.update(auth, id, dto);
  }

  @Delete(':id')
  @ApiOperation({ summary: 'Delete a dashboard (boards are untouched)' })
  remove(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.dashboards.remove(auth, id);
  }
}
