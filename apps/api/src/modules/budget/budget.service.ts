import { Controller, Get, Inject, Injectable, Module, Param, ParseUUIDPipe, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { and, asc, eq, inArray, isNull } from 'drizzle-orm';
import { Database, DRIZZLE } from '../../db/db.module';
import { itemIsLive } from '../../db/live';
import { columns, columnValues, groups, items } from '../../db/schema';
import { ApiTokenScope } from '../../common/api-scopes';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { BoardAccessService } from '../access/board-access.service';
import { BoardContextService } from '../access/board-context.service';
import { budgetRollup } from './budget-rollup';

/** `GET /v1/boards/:id/budget-summary` (docs/api/currency.md). */
@Injectable()
export class BudgetService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly ctx: BoardContextService,
    private readonly boardAccess: BoardAccessService,
  ) {}

  async summary(auth: AuthContext, boardId: string) {
    await this.ctx.visibleBoard(auth, boardId);
    const [cols, groupRows, hidden] = await Promise.all([
      this.db
        .select({ id: columns.id, title: columns.title, type: columns.type, settings: columns.settings })
        .from(columns)
        .where(and(eq(columns.boardId, boardId), eq(columns.type, 'currency'), eq(columns.scope, 'items')))
        .orderBy(asc(columns.position)),
      this.db
        .select({ id: groups.id, title: groups.title, color: groups.color })
        .from(groups)
        .where(eq(groups.boardId, boardId))
        .orderBy(asc(groups.position)),
      this.boardAccess.hiddenColumnIds(auth, boardId),
    ]);
    // Columns hidden from the caller do not count.
    const visible = cols.filter((c) => !hidden.has(c.id));
    const ids = visible.map((c) => c.id);
    const values = ids.length
      ? await this.db
          .select({ itemId: items.id, groupId: items.groupId, columnId: columnValues.columnId, value: columnValues.value })
          .from(columnValues)
          .innerJoin(items, eq(items.id, columnValues.itemId))
          .where(and(eq(items.boardId, boardId), isNull(items.parentItemId), itemIsLive(), inArray(columnValues.columnId, ids)))
      : [];
    const byItem = new Map<string, { id: string; groupId: string; values: Record<string, unknown> }>();
    for (const v of values) {
      const item = byItem.get(v.itemId) ?? { id: v.itemId, groupId: v.groupId, values: {} };
      item.values[v.columnId] = v.value;
      byItem.set(v.itemId, item);
    }
    return { boardId, ...budgetRollup(visible, [...byItem.values()], groupRows) };
  }
}

@ApiTags('boards')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@ApiTokenScope({ read: 'boards:read', write: 'boards:write' })
@Controller('boards/:id/budget-summary')
export class BudgetController {
  constructor(private readonly budget: BudgetService) {}

  @Get()
  @ApiOperation({ summary: 'Budget vs committed vs actual per currency, for the board and each group (currency columns with a budget role)' })
  summary(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.budget.summary(auth, id);
  }
}

/** Budget roll-up over currency columns (docs/api/currency.md). */
@Module({ controllers: [BudgetController], providers: [BudgetService] })
export class BudgetModule {}
