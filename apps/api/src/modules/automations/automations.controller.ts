import { Body, Controller, Delete, Get, HttpCode, Param, ParseUUIDPipe, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { RequiresFeature } from '../settings/feature.guard';
import { ApiBearerAuth, ApiBody, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { ApiTokenScope } from '../../common/api-scopes';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { AutomationsService } from './automations.service';

/**
 * Rule bodies are nested JSON validated with zod in the service (see
 * `automation-config.ts` and docs/api/automations.md), so they are taken as
 * plain objects here rather than class-validator DTOs.
 */
@ApiTags('automations')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@RequiresFeature('automations')
@ApiTokenScope({ read: 'automations:read', write: 'automations:write' })
@Controller()
export class AutomationsController {
  constructor(private readonly automations: AutomationsService) {}

  @Get('automations/recipes')
  @ApiOperation({ summary: 'Recipe catalog: fill-in-the-blank sentences that instantiate into rules' })
  recipes() {
    return this.automations.recipes();
  }

  @Get('boards/:boardId/automations')
  @ApiOperation({ summary: "The board's automation rules (anyone who can see the board)" })
  list(@CurrentAuth() auth: AuthContext, @Param('boardId', ParseUUIDPipe) boardId: string) {
    return this.automations.list(auth, boardId);
  }

  @Post('boards/:boardId/automations')
  @ApiOperation({ summary: 'Create a rule from a config or from a recipe (board editors)' })
  @ApiBody({ schema: { type: 'object', example: { trigger: { type: 'item_created', config: {} }, actions: [{ type: 'assign_creator', columnId: '…' }] } } })
  create(@CurrentAuth() auth: AuthContext, @Param('boardId', ParseUUIDPipe) boardId: string, @Body() body: unknown) {
    return this.automations.create(auth, boardId, body);
  }

  @Post('boards/:boardId/automations/test')
  @HttpCode(200)
  @ApiOperation({ summary: 'Dry-run an unsaved rule against an item: `{ rule, itemId }`' })
  testDraft(@CurrentAuth() auth: AuthContext, @Param('boardId', ParseUUIDPipe) boardId: string, @Body() body: { rule?: unknown; itemId?: unknown }) {
    return this.automations.test(auth, { boardId, rule: body?.rule }, body?.itemId);
  }

  @Get('boards/:boardId/automation-runs')
  @ApiOperation({ summary: 'Recent automation runs on the board, newest first' })
  @ApiQuery({ name: 'limit', required: false })
  @ApiQuery({ name: 'before', required: false, description: 'ISO timestamp: runs started before it (paging)' })
  boardRuns(@CurrentAuth() auth: AuthContext, @Param('boardId', ParseUUIDPipe) boardId: string, @Query() query: { limit?: string; before?: string }) {
    return this.automations.boardRuns(auth, boardId, query);
  }

  @Get('automations/:id')
  get(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.automations.get(auth, id);
  }

  @Patch('automations/:id')
  @ApiOperation({ summary: 'Partial update; the resulting rule is revalidated as a whole' })
  update(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() body: unknown) {
    return this.automations.update(auth, id, body);
  }

  @Delete('automations/:id')
  remove(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.automations.remove(auth, id);
  }

  @Post('automations/:id/enable')
  @HttpCode(200)
  enable(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.automations.setEnabled(auth, id, true);
  }

  @Post('automations/:id/disable')
  @HttpCode(200)
  disable(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.automations.setEnabled(auth, id, false);
  }

  @Get('automations/:id/runs')
  @ApiOperation({ summary: "The rule's run log, newest first" })
  @ApiQuery({ name: 'limit', required: false })
  @ApiQuery({ name: 'before', required: false })
  runs(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Query() query: { limit?: string; before?: string }) {
    return this.automations.runs(auth, id, query);
  }

  @Post('automations/:id/test')
  @HttpCode(200)
  @ApiOperation({ summary: 'Dry-run the saved rule against an item: `{ itemId }` — nothing is written' })
  test(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() body: { itemId?: unknown }) {
    return this.automations.test(auth, { ruleId: id }, body?.itemId);
  }
}
