import { Body, Controller, Delete, Get, Param, ParseUUIDPipe, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { RequiresFeature } from '../settings/feature.guard';
import { ApiBearerAuth, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import { and, asc, eq, inArray } from 'drizzle-orm';
import { Inject } from '@nestjs/common';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { ApiTokenScope } from '../../common/api-scopes';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { Database, DRIZZLE } from '../../db/db.module';
import { itemIsLive } from '../../db/live';
import { columns, items } from '../../db/schema';
import { BoardContextService } from '../access/board-context.service';
import { displayFormula, FUNCTIONS } from './formula';
import { LinksService } from './links.service';
import { RelationSettingsService } from './relation-settings.service';
import { RelationsService } from './relations.service';
import { AddLinkDto, ManualTimeEntryDto, UpdateTimeEntryDto, ValidateFormulaDto } from './relations.dto';
import { TimeTrackingService } from './time-tracking.service';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

@ApiTags('relations')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@ApiTokenScope({ read: 'boards:read', write: 'boards:write' })
@Controller()
export class RelationsController {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly links: LinksService,
    private readonly relations: RelationsService,
    private readonly time: TimeTrackingService,
    private readonly settings: RelationSettingsService,
    private readonly ctx: BoardContextService,
  ) {}

  // -------------------------------------------------------------- links

  @Get('items/:id/links')
  @ApiOperation({ summary: "An item's links (both directions) with the linked items' board and status; restricted ones are not named" })
  @ApiQuery({ name: 'includeConnect', required: false, description: 'Also list connect-boards links' })
  listLinks(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Query('includeConnect') includeConnect?: string) {
    return this.links.list(auth, id, { includeConnect: includeConnect === 'true' || includeConnect === '1' });
  }

  @Post('items/:id/links')
  @ApiOperation({ summary: 'Link this item to another (blocks, is_blocked_by, relates_to, duplicates, clones, parent, child, …)' })
  addLink(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: AddLinkDto) {
    return this.links.add(auth, id, dto);
  }

  @Delete('item-links/:id')
  @ApiOperation({ summary: 'Remove a link (anyone who can edit either item)' })
  removeLink(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.links.remove(auth, id);
  }

  // ---------------------------------------------------------- computed

  @Get('boards/:id/computed')
  @ApiOperation({ summary: 'Recomputed link-backed and computed column values for some items (after item.computed_changed)' })
  @ApiQuery({ name: 'itemIds', required: true, description: 'Comma-separated item ids (max 500)' })
  async computed(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) boardId: string, @Query('itemIds') itemIds = '') {
    await this.ctx.visibleBoard(auth, boardId);
    const ids = [...new Set(itemIds.split(',').map((s) => s.trim()).filter((s) => UUID.test(s)))].slice(0, 500);
    const live = ids.length
      ? await this.db
          .select({ id: items.id })
          .from(items)
          .where(and(eq(items.boardId, boardId), inArray(items.id, ids), itemIsLive()))
      : [];
    const result = await this.relations.computeForBoardItems(this.db, auth, boardId, live.map((r) => r.id));
    return {
      values: Object.fromEntries(result.values),
      childProgress: Object.fromEntries(result.childProgress),
    };
  }

  // ----------------------------------------------------------- formulas

  @Get('formulas/functions')
  @RequiresFeature('formulas')
  @ApiOperation({ summary: 'The formula functions with their arity, for editors' })
  functions() {
    return Object.entries(FUNCTIONS).map(([name, spec]) => ({
      name,
      minArgs: spec.minArgs,
      maxArgs: spec.maxArgs === Infinity ? null : spec.maxArgs,
      params: spec.params,
      returns: typeof spec.returns === 'string' ? spec.returns : 'any',
    }));
  }

  @Post('boards/:id/formulas/validate')
  @RequiresFeature('formulas')
  // Validation writes nothing, so a read token may call it.
  @ApiTokenScope('boards:read')
  @ApiOperation({ summary: 'Check a formula against this board without saving it (400 with the error, or its canonical form and type)' })
  async validateFormula(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) boardId: string, @Body() dto: ValidateFormulaDto) {
    await this.ctx.visibleBoard(auth, boardId);
    const scope = dto.scope ?? 'items';
    const prepared = await this.settings.prepare(auth, boardId, 'formula', scope, { formula: dto.formula }, dto.columnId);
    const cols = await this.db
      .select()
      .from(columns)
      .where(and(eq(columns.boardId, boardId), eq(columns.scope, scope)))
      .orderBy(asc(columns.position));
    return {
      ok: true,
      formula: prepared.formula,
      display: displayFormula(String(prepared.formula ?? ''), cols),
      resultType: prepared.resultType,
    };
  }

  // ----------------------------------------------------- time tracking

  @Get('items/:id/columns/:columnId/time-entries')
  @RequiresFeature('time_tracking')
  @ApiOperation({ summary: 'Time entries of one time tracking cell, oldest first, plus its value' })
  listEntries(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('columnId', ParseUUIDPipe) columnId: string,
  ) {
    return this.time.list(auth, id, columnId);
  }

  @Post('items/:id/columns/:columnId/timer/start')
  @RequiresFeature('time_tracking')
  @ApiOperation({ summary: 'Start your timer on this item (409 when it is already running)' })
  startTimer(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Param('columnId', ParseUUIDPipe) columnId: string) {
    return this.time.start(auth, id, columnId);
  }

  @Post('items/:id/columns/:columnId/timer/stop')
  @RequiresFeature('time_tracking')
  @ApiOperation({ summary: 'Stop your running timer on this item (409 when none is running)' })
  stopTimer(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Param('columnId', ParseUUIDPipe) columnId: string) {
    return this.time.stop(auth, id, columnId);
  }

  @Post('items/:id/columns/:columnId/time-entries')
  @RequiresFeature('time_tracking')
  @ApiOperation({ summary: 'Add a manual time entry (start + end or duration, optional note)' })
  addEntry(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('columnId', ParseUUIDPipe) columnId: string,
    @Body() dto: ManualTimeEntryDto,
  ) {
    return this.time.addManual(auth, id, columnId, dto);
  }

  @Patch('time-entries/:id')
  @RequiresFeature('time_tracking')
  @ApiOperation({ summary: 'Edit a time entry (owner, board owners, admins)' })
  updateEntry(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateTimeEntryDto) {
    return this.time.update(auth, id, dto);
  }

  @Delete('time-entries/:id')
  @RequiresFeature('time_tracking')
  @ApiOperation({ summary: 'Delete a time entry (owner, board owners, admins)' })
  deleteEntry(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.time.remove(auth, id);
  }
}
