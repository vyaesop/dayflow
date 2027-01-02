import { BadRequestException, Body, Controller, Delete, Get, HttpCode, Param, ParseUUIDPipe, Patch, Post, Put, Query, UseGuards } from '@nestjs/common';
import { RequiresFeature } from '../settings/feature.guard';
import { ApiBearerAuth, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { ApiTokenScope } from '../../common/api-scopes';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { AgileService } from './agile.service';
import {
  CompleteSprintDto,
  CreateReleaseDto,
  CreateSprintDto,
  DateRangeQuery,
  ItemIdsDto,
  RankItemsDto,
  ReleaseVersionDto,
  SetFixVersionsDto,
  SetWorkflowDto,
  StartSprintDto,
  UpdateAgileSettingsDto,
  UpdateReleaseDto,
  UpdateSprintDto,
} from './dto/agile.dto';
import { ReleasesService } from './releases.service';
import type { ReportUnit } from './reports';
import { ReportsService } from './reports.service';
import { SprintsService } from './sprints.service';
import { WorkflowService } from './workflow.service';

const optionalUuid = new ParseUUIDPipe({ optional: true });

function unitOf(raw: string | undefined): ReportUnit {
  if (raw === undefined || raw === 'points') return 'points';
  if (raw === 'count') return 'count';
  throw new BadRequestException('unit must be points or count');
}

/** Agile endpoints — see docs/api/agile.md. */
@ApiTags('agile')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@RequiresFeature('agile')
@ApiTokenScope({ read: 'boards:read', write: 'boards:write' })
@Controller()
export class AgileController {
  constructor(
    private readonly agile: AgileService,
    private readonly workflows: WorkflowService,
    private readonly sprints: SprintsService,
    private readonly releases: ReleasesService,
    private readonly reports: ReportsService,
  ) {}

  // ---------------------------------------------------------------- settings

  @Get('boards/:id/agile')
  @ApiOperation({ summary: 'Agile settings: scrum mode, estimate/status/sprint/type columns, item types, workflows' })
  getSettings(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.agile.getSettings(auth, id);
  }

  @Patch('boards/:id/agile')
  @ApiOperation({ summary: 'Change agile settings (board owners)' })
  updateSettings(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateAgileSettingsDto) {
    return this.agile.updateSettings(auth, id, dto);
  }

  @Get('boards/:id/agile/items')
  @ApiOperation({ summary: 'Per-item agile facts: type, sprint, rank, estimate, status, fix versions, missing required columns' })
  itemsInfo(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.agile.itemsInfo(auth, id);
  }

  @Post('boards/:id/agile/backfill-history')
  @HttpCode(200)
  @ApiOperation({ summary: 'Import older status changes from the activity log into the status history (board owners, idempotent)' })
  backfill(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.agile.backfillHistory(auth, id);
  }

  // ----------------------------------------------------------------- backlog

  @Get('boards/:id/backlog')
  @ApiOperation({ summary: 'Scrum backlog: open sprints with their ranked items, then the ranked backlog' })
  backlog(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.agile.backlog(auth, id);
  }

  @Post('boards/:id/backlog/rank')
  @HttpCode(200)
  @ApiOperation({ summary: 'Re-rank items (as a block) in the board-wide backlog ranking' })
  rank(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: RankItemsDto) {
    return this.agile.rank(auth, id, dto);
  }

  // --------------------------------------------------------------- workflows

  @Get('columns/:id/workflow')
  @ApiOperation({ summary: "A status column's workflow (null when it has none) and labels" })
  getWorkflow(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.workflows.getForColumn(auth, id);
  }

  @Put('columns/:id/workflow')
  @ApiOperation({ summary: 'Set a status column workflow: transitions, conditions, initial/done labels (board owners)' })
  setWorkflow(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: SetWorkflowDto) {
    return this.workflows.setForColumn(auth, id, dto);
  }

  @Delete('columns/:id/workflow')
  @ApiOperation({ summary: 'Remove a status column workflow (board owners)' })
  deleteWorkflow(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.workflows.deleteForColumn(auth, id);
  }

  @Get('items/:id/transitions')
  @ApiOperation({ summary: 'Allowed next status labels for the caller, per workflow status column' })
  @ApiQuery({ name: 'columnId', required: false })
  transitions(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Query('columnId', optionalUuid) columnId?: string) {
    return this.workflows.transitionsForItem(auth, id, columnId);
  }

  @Get('items/:id/status-history')
  @ApiOperation({ summary: 'Status changes of an item, newest first' })
  @ApiQuery({ name: 'columnId', required: false })
  statusHistory(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Query('columnId', optionalUuid) columnId?: string) {
    return this.agile.statusHistory(auth, id, columnId);
  }

  // ----------------------------------------------------------------- sprints

  @Get('boards/:id/sprints')
  @ApiOperation({ summary: 'Sprints of a board with item/point totals (closed ones with includeClosed=true)' })
  @ApiQuery({ name: 'includeClosed', required: false })
  listSprints(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Query('includeClosed') includeClosed?: string) {
    return this.sprints.list(auth, id, { includeClosed: includeClosed === 'true' });
  }

  @Post('boards/:id/sprints')
  @ApiOperation({ summary: 'Create a planned sprint' })
  createSprint(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: CreateSprintDto) {
    return this.sprints.create(auth, id, dto);
  }

  @Get('sprints/:id')
  @ApiOperation({ summary: 'One sprint with totals and capacity' })
  getSprint(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.sprints.get(auth, id);
  }

  @Patch('sprints/:id')
  @ApiOperation({ summary: 'Edit a sprint (name, goal, dates, capacity)' })
  updateSprint(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateSprintDto) {
    return this.sprints.update(auth, id, dto);
  }

  @Delete('sprints/:id')
  @ApiOperation({ summary: 'Delete a planned sprint (its items return to the backlog)' })
  deleteSprint(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.sprints.remove(auth, id);
  }

  @Post('sprints/:id/start')
  @HttpCode(200)
  @ApiOperation({ summary: 'Start a planned sprint (one active per board; 409 sprint_already_active)' })
  startSprint(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: StartSprintDto) {
    return this.sprints.start(auth, id, dto);
  }

  @Post('sprints/:id/complete')
  @HttpCode(200)
  @ApiOperation({ summary: 'Complete the active sprint; unfinished items go to the backlog, a planned sprint or a new one' })
  completeSprint(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: CompleteSprintDto) {
    return this.sprints.complete(auth, id, dto);
  }

  @Post('sprints/:id/items')
  @HttpCode(200)
  @ApiOperation({ summary: 'Put items into the sprint' })
  addSprintItems(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: ItemIdsDto) {
    return this.sprints.addItems(auth, id, dto.itemIds);
  }

  @Post('sprints/:id/items/remove')
  @HttpCode(200)
  @ApiOperation({ summary: 'Take items out of the sprint (back to the backlog)' })
  removeSprintItems(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: ItemIdsDto) {
    return this.sprints.removeItems(auth, id, dto.itemIds);
  }

  @Get('sprints/:id/burndown')
  @ApiOperation({ summary: 'Burndown/burnup series (scope, completed, remaining, ideal per day) with scope changes' })
  @ApiQuery({ name: 'unit', required: false, enum: ['points', 'count'] })
  burndown(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Query('unit') unit?: string) {
    return this.reports.burndown(auth, id, unitOf(unit));
  }

  // ---------------------------------------------------------------- releases

  @Get('boards/:id/releases')
  @ApiOperation({ summary: 'Versions of a board with progress' })
  listReleases(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.releases.list(auth, id);
  }

  @Post('boards/:id/releases')
  @ApiOperation({ summary: 'Create a version' })
  createRelease(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: CreateReleaseDto) {
    return this.releases.create(auth, id, dto);
  }

  @Patch('releases/:id')
  @ApiOperation({ summary: 'Edit a version' })
  updateRelease(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateReleaseDto) {
    return this.releases.update(auth, id, dto);
  }

  @Delete('releases/:id')
  @ApiOperation({ summary: 'Delete a version (items lose that fix version)' })
  deleteRelease(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.releases.remove(auth, id);
  }

  @Post('releases/:id/items')
  @HttpCode(200)
  @ApiOperation({ summary: 'Add the version as a fix version of items' })
  addReleaseItems(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: ItemIdsDto) {
    return this.releases.addItems(auth, id, dto.itemIds);
  }

  @Post('releases/:id/items/remove')
  @HttpCode(200)
  @ApiOperation({ summary: 'Remove the version from items' })
  removeReleaseItems(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: ItemIdsDto) {
    return this.releases.removeItems(auth, id, dto.itemIds);
  }

  @Get('releases/:id/notes')
  @ApiOperation({ summary: 'Release notes: items grouped by type with status, plus Markdown' })
  notes(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.releases.notes(auth, id);
  }

  @Post('releases/:id/release')
  @HttpCode(200)
  @ApiOperation({ summary: 'Mark released (422 release_has_unresolved_items unless told what to do with them)' })
  release(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: ReleaseVersionDto) {
    return this.releases.release(auth, id, dto);
  }

  @Post('releases/:id/unrelease')
  @HttpCode(200)
  @ApiOperation({ summary: 'Mark a version unreleased again' })
  unrelease(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.releases.unrelease(auth, id);
  }

  @Put('items/:id/fix-versions')
  @ApiOperation({ summary: "Replace an item's fix versions" })
  setFixVersions(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: SetFixVersionsDto) {
    return this.releases.setFixVersions(auth, id, dto.releaseIds);
  }

  // ----------------------------------------------------------------- reports

  @Get('boards/:id/reports/velocity')
  @ApiOperation({ summary: 'Committed vs completed per closed sprint' })
  @ApiQuery({ name: 'unit', required: false, enum: ['points', 'count'] })
  @ApiQuery({ name: 'limit', required: false })
  velocity(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Query('unit') unit?: string, @Query('limit') limit?: string) {
    return this.reports.velocity(auth, id, unitOf(unit), Number(limit ?? 10) || 10);
  }

  @Get('boards/:id/reports/cumulative-flow')
  @ApiOperation({ summary: 'Items per status label at the end of each day' })
  cumulativeFlow(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Query() query: DateRangeQuery) {
    return this.reports.cumulativeFlow(auth, id, query);
  }

  @Get('boards/:id/reports/cycle-time')
  @ApiOperation({ summary: 'Cycle and lead time distribution and percentiles of items finished in the range' })
  cycleTime(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Query() query: DateRangeQuery) {
    return this.reports.cycleTime(auth, id, query);
  }

  @Get('boards/:id/reports/created-vs-resolved')
  @ApiOperation({ summary: 'Items created vs resolved per day' })
  createdVsResolved(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Query() query: DateRangeQuery) {
    return this.reports.createdVsResolved(auth, id, query);
  }
}
