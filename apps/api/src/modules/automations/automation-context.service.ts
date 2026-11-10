import { Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, asc, eq, inArray, ne } from 'drizzle-orm';
import { Database, DRIZZLE } from '../../db/db.module';
import { boardIsLive } from '../../db/live';
import { accountMembers, automationRules, boards, columns, columnValues, groups, items, userProfiles } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardAccessService } from '../access/board-access.service';
import { BoardContextService } from '../access/board-context.service';
import type { QueryItem } from '../boards/view-query';
import { parseStoredRule, validateRuleConfig, type BoardShape, type RuleConfig, type RuleInput, type ShapeColumn } from './automation-config';

export type RuleRow = typeof automationRules.$inferSelect;

/** An item as automations see it: identity, placement, values. */
export interface ItemState {
  id: string;
  boardId: string;
  groupId: string;
  name: string;
  serial: number;
  parentItemId: string | null;
  createdByUserId: string | null;
  createdAt: Date;
  updatedAt: Date;
  archivedAt: Date | null;
  trashedAt: Date | null;
  values: Record<string, unknown>;
}

/**
 * Loads what rule validation and execution need — the board's shape, the
 * creator's authority, items with their values — so the CRUD service and the
 * engine apply exactly the same checks.
 */
@Injectable()
export class AutomationContextService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly access: BoardAccessService,
    private readonly ctx: BoardContextService,
  ) {}

  /**
   * The board's columns, groups and the account's active members, plus the
   * move-to-board targets `actions` mention that `viewer` may edit.
   */
  async loadShape(accountId: string, boardId: string, actions: Array<{ type: string }>, viewer: AuthContext): Promise<BoardShape> {
    const targetIds = [
      ...new Set(
        actions.flatMap((a) => {
          const boardId = (a as { boardId?: unknown }).boardId;
          return a.type === 'move_to_board' && typeof boardId === 'string' ? [boardId] : [];
        }),
      ),
    ];
    const [cols, groupRows, members, targets] = await Promise.all([
      this.db.select().from(columns).where(eq(columns.boardId, boardId)).orderBy(asc(columns.position)),
      this.db.select({ id: groups.id, title: groups.title }).from(groups).where(eq(groups.boardId, boardId)).orderBy(asc(groups.position)),
      this.db
        .select({ userId: accountMembers.userId })
        .from(accountMembers)
        .where(and(eq(accountMembers.accountId, accountId), eq(accountMembers.status, 'active'))),
      targetIds.length
        ? this.db
            .select({ id: boards.id, name: boards.name })
            .from(boards)
            .where(and(inArray(boards.id, targetIds), eq(boards.accountId, accountId), ne(boards.id, boardId), boardIsLive(), this.access.visibleTo(viewer)))
        : Promise.resolve([] as Array<{ id: string; name: string }>),
    ]);

    const boardMap = new Map<string, { name: string; groupIds: string[] }>();
    for (const target of targets) {
      if (!(await this.ctx.canEdit(viewer, target.id))) continue;
      const g = await this.db.select({ id: groups.id }).from(groups).where(eq(groups.boardId, target.id));
      boardMap.set(target.id, { name: target.name, groupIds: g.map((x) => x.id) });
    }

    return {
      boardId,
      columns: cols.map(
        (c): ShapeColumn => ({ id: c.id, type: c.type, title: c.title, settings: c.settings, position: c.position, scope: c.scope }),
      ),
      groups: groupRows,
      memberIds: new Set(members.map((m) => m.userId)),
      boards: boardMap,
    };
  }

  /** Validates a parsed rule for `boardId` as seen by `viewer`. Throws AutomationConfigError. */
  async validate(accountId: string, boardId: string, input: Pick<RuleInput, 'trigger' | 'conditions' | 'actions' | 'timezone'>, viewer: AuthContext): Promise<{ config: RuleConfig; shape: BoardShape }> {
    const shape = await this.loadShape(accountId, boardId, input.actions, viewer);
    return { config: validateRuleConfig(input, shape), shape };
  }

  /** Revalidates a stored rule against the board as it is now. Throws AutomationConfigError. */
  async revalidate(rule: RuleRow, viewer: AuthContext): Promise<{ config: RuleConfig; shape: BoardShape }> {
    return this.validate(rule.accountId, rule.boardId, parseStoredRule(rule), viewer);
  }

  /**
   * The rule's authority: its creator as an AuthContext, provided they are
   * still an active member who can see and edit the board. Returns the
   * problem otherwise.
   */
  async authority(rule: Pick<RuleRow, 'accountId' | 'boardId' | 'createdByUserId'>): Promise<{ auth: AuthContext } | { problem: string }> {
    if (!rule.createdByUserId) return { problem: "The rule's creator no longer exists" };
    const [member] = await this.db
      .select({ role: accountMembers.role, status: accountMembers.status })
      .from(accountMembers)
      .where(and(eq(accountMembers.accountId, rule.accountId), eq(accountMembers.userId, rule.createdByUserId)))
      .limit(1);
    if (!member || member.status !== 'active') return { problem: "The rule's creator is no longer an active member of this account" };
    const auth: AuthContext = { userId: rule.createdByUserId, accountId: rule.accountId, role: member.role };
    try {
      await this.ctx.visibleBoard(auth, rule.boardId);
    } catch (err) {
      if (err instanceof NotFoundException) return { problem: "The rule's creator can no longer see this board" };
      throw err;
    }
    if (!(await this.ctx.canEdit(auth, rule.boardId))) return { problem: "The rule's creator can no longer edit this board" };
    return { auth };
  }

  /** An item with its values, whatever its archive/trash state; null when it no longer exists. */
  async loadItem(itemId: string): Promise<ItemState | null> {
    const [row] = await this.db.select().from(items).where(eq(items.id, itemId)).limit(1);
    if (!row) return null;
    const values = await this.db.select({ columnId: columnValues.columnId, value: columnValues.value }).from(columnValues).where(eq(columnValues.itemId, itemId));
    return {
      id: row.id,
      boardId: row.boardId,
      groupId: row.groupId,
      name: row.name,
      serial: row.serial,
      parentItemId: row.parentItemId,
      createdByUserId: row.createdByUserId,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      archivedAt: row.archivedAt,
      trashedAt: row.trashedAt,
      values: Object.fromEntries(values.map((v) => [v.columnId, v.value])),
    };
  }

  /** Display names for the given users (for templates). */
  async names(userIds: Iterable<string>): Promise<Record<string, string>> {
    const ids = [...new Set(userIds)].filter(Boolean);
    if (!ids.length) return {};
    const rows = await this.db.select({ userId: userProfiles.userId, fullName: userProfiles.fullName }).from(userProfiles).where(inArray(userProfiles.userId, ids));
    return Object.fromEntries(rows.map((r) => [r.userId, r.fullName]));
  }

  /** Active account members among `userIds`. */
  async activeMembers(accountId: string, userIds: string[]): Promise<string[]> {
    const ids = [...new Set(userIds)].filter(Boolean);
    if (!ids.length) return [];
    const rows = await this.db
      .select({ userId: accountMembers.userId })
      .from(accountMembers)
      .where(and(eq(accountMembers.accountId, accountId), eq(accountMembers.status, 'active'), inArray(accountMembers.userId, ids)));
    const ok = new Set(rows.map((r) => r.userId));
    return ids.filter((id) => ok.has(id));
  }

  async boardName(boardId: string): Promise<string> {
    const [row] = await this.db.select({ name: boards.name }).from(boards).where(eq(boards.id, boardId)).limit(1);
    return row?.name ?? '';
  }
}

/** The view-query engine's item shape, so conditions mean exactly what saved-view filters mean. */
export function toQueryItem(item: ItemState): QueryItem {
  return {
    id: item.id,
    name: item.name,
    position: 0,
    values: item.values,
    serial: item.serial,
    createdAt: item.createdAt.toISOString(),
    updatedAt: item.updatedAt.toISOString(),
    groupId: item.groupId,
  };
}

/** User ids held in people cells of an item (for template name lookups). */
export function peopleIn(values: Record<string, unknown>): string[] {
  const out: string[] = [];
  for (const v of Object.values(values)) {
    const ids = (v as { userIds?: unknown } | null)?.userIds;
    if (Array.isArray(ids)) out.push(...ids.filter((x): x is string => typeof x === 'string'));
  }
  return out;
}
