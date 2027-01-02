import { BadRequestException, Inject, Injectable, NotFoundException, Optional } from '@nestjs/common';
import { and, asc, desc, eq, inArray, isNull, sql } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { boards, columns, columnValues, items, itemStatusHistory, sprints, sprintScopeChanges } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardContextService } from '../access/board-context.service';
import { labelIdOf, labelsOf, loadAgileSettings, loadWorkflow, primaryStatusColumn } from './agile-store';
import {
  dayKey,
  daysBetween,
  distribution,
  flowTimes,
  groupDaysByPeriod,
  sprintSeries,
  velocitySummary,
  type ItemTimeline,
  type ReportUnit,
  type ScopeEvent,
  type SprintSeries,
  type VelocityEntry,
} from './reports';
import { doneLabelsOf } from './workflow';
import { fiscalPeriodOf } from '../../common/ethiopian-calendar';
import { SettingsService } from '../settings/settings.service';
import { localDateIn, zonedTimeToUtc } from '../automations/automation-time';

const MAX_RANGE_DAYS = 366;
const DAY_MS = 24 * 60 * 60 * 1000;

export type SprintRow = typeof sprints.$inferSelect;

/** What a closed sprint caches in `sprints.report`. */
export interface SprintReportCache {
  version: 1;
  statusColumnId: string | null;
  doneLabelIds: string[];
  points: SprintSeries;
  count: SprintSeries;
}

/**
 * Report endpoints. Everything is computed from `item_status_history`
 * (written with every status change) and `sprint_scope_changes`; cumulative
 * flow and created-vs-resolved aggregate in SQL, sprint series and flow
 * times replay timelines through the pure functions in `reports.ts`.
 * Closed sprints serve their burndown/velocity from the cache written at
 * completion.
 */
@Injectable()
export class ReportsService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly ctx: BoardContextService,
    @Optional() private readonly settings?: SettingsService,
  ) {}

  /** Report days are calendar days in the organisation's time zone (default UTC). */
  private async tz(accountId: string): Promise<string> {
    return (await this.settings?.timezoneFor(accountId)) ?? 'UTC';
  }

  // -------------------------------------------------------------- sprints

  async burndown(auth: AuthContext, sprintId: string, unit: ReportUnit) {
    const sprint = await this.visibleSprint(auth, sprintId);
    if (!sprint.startedAt) throw new BadRequestException('The sprint has not started yet');
    const cached = sprint.report as SprintReportCache | null;
    const series = sprint.state === 'closed' && cached?.version === 1 ? cached[unit] : (await this.computeSprintReport(this.db, sprint, new Date()))[unit];
    return {
      sprint: presentSprintRef(sprint),
      capacityPoints: sprint.capacityPoints,
      cached: sprint.state === 'closed' && !!cached,
      ...series,
    };
  }

  /** Both series (points and count) for one sprint at `now`, plus the done labels used. */
  async computeSprintReport(exec: Executor, sprint: SprintRow, now: Date): Promise<SprintReportCache> {
    const settings = await loadAgileSettings(exec, sprint.boardId);
    const statusColumn = await primaryStatusColumn(exec, sprint.boardId, settings);
    const done = statusColumn ? doneLabelsOf(await loadWorkflow(exec, statusColumn), labelsOf(statusColumn)) : [];
    const scopeRows = await exec
      .select()
      .from(sprintScopeChanges)
      .where(eq(sprintScopeChanges.sprintId, sprint.id))
      .orderBy(asc(sprintScopeChanges.at), asc(sprintScopeChanges.id));
    const scope: ScopeEvent[] = scopeRows.map((r) => ({
      itemId: r.itemId,
      kind: r.kind as ScopeEvent['kind'],
      points: r.points,
      previousPoints: r.previousPoints,
      at: r.at,
    }));
    const itemIds = [...new Set(scope.map((s) => s.itemId))];
    const timelines = statusColumn ? await this.loadTimelines(exec, statusColumn.id, { itemIds }) : new Map();
    const window = {
      startedAt: sprint.startedAt!,
      endDate: sprint.endDate ?? dayKey(sprint.startedAt!),
      completedAt: sprint.completedAt,
    };
    const doneSet = new Set(done);
    return {
      version: 1,
      statusColumnId: statusColumn?.id ?? null,
      doneLabelIds: done,
      points: sprintSeries({ sprint: window, scope, timelines, doneLabelIds: doneSet, unit: 'points', now }),
      count: sprintSeries({ sprint: window, scope, timelines, doneLabelIds: doneSet, unit: 'count', now }),
    };
  }

  async velocity(auth: AuthContext, boardId: string, unit: ReportUnit, limit: number) {
    await this.ctx.visibleBoard(auth, boardId);
    const rows = await this.db
      .select()
      .from(sprints)
      .where(and(eq(sprints.boardId, boardId), eq(sprints.state, 'closed')))
      .orderBy(desc(sprints.completedAt))
      .limit(Math.min(Math.max(limit, 1), 50));
    // Ethiopian-calendar organisations get each sprint's EFY quarter for grouping.
    const calendar = (await this.settings?.calendarFor(auth.accountId)) === 'ethiopian' ? 'ethiopian' : null;
    const tz = calendar ? await this.tz(auth.accountId) : null;
    const entries: VelocityEntry[] = [];
    for (const sprint of rows.reverse()) {
      let cache = sprint.report as SprintReportCache | null;
      if (cache?.version !== 1) cache = await this.computeSprintReport(this.db, sprint, sprint.completedAt ?? new Date());
      const series = cache[unit];
      entries.push({
        ...(calendar && sprint.completedAt ? { period: fiscalPeriodOf(localDateIn(sprint.completedAt, tz!), calendar) } : {}),
        sprintId: sprint.id,
        name: sprint.name,
        startedAt: sprint.startedAt?.toISOString() ?? null,
        completedAt: sprint.completedAt?.toISOString() ?? null,
        committed: series.committed,
        completed: series.completedAtEnd,
      });
    }
    return { unit, ...velocitySummary(entries) };
  }

  // ----------------------------------------------------------- board flow

  /** Items per status label at the end of each day — one SQL pass over the history. */
  async cumulativeFlow(auth: AuthContext, boardId: string, query: { from?: string; to?: string; columnId?: string }) {
    await this.ctx.visibleBoard(auth, boardId);
    const column = await this.reportColumn(boardId, query.columnId);
    const tz = await this.tz(auth.accountId);
    const { from, to } = range(query.from, query.to, tz);
    const result = await this.db.execute<{ day: string; label: string | null; n: number }>(sql`
      with days as (
        select d::date as day, ((d::date + 1)::timestamp at time zone ${tz}) as day_end
        from generate_series(${from}::date, ${to}::date, interval '1 day') d
      ),
      its as (
        select i.id, i.created_at, i.trashed_at, cv.value->>'labelId' as current
        from ${items} i
        left join ${columnValues} cv on cv.item_id = i.id and cv.column_id = ${column.id}
        where i.board_id = ${boardId} and i.parent_item_id is null
      )
      -- The label at the end of each day: the last change before then; before
      -- the first change, that change's "from"; with no history, the current
      -- label. Arrays tell "found a null label" apart from "found nothing".
      select to_char(days.day, 'YYYY-MM-DD') as day, st.label, count(*)::int as n
      from days
      join its on its.created_at < days.day_end and (its.trashed_at is null or its.trashed_at >= days.day_end)
      cross join lateral (
        select (coalesce(
          (select array[h.to_label_id]::text[] from ${itemStatusHistory} h
            where h.item_id = its.id and h.column_id = ${column.id} and h.changed_at < days.day_end
            order by h.changed_at desc, h.id desc limit 1),
          (select array[h.from_label_id]::text[] from ${itemStatusHistory} h
            where h.item_id = its.id and h.column_id = ${column.id}
            order by h.changed_at asc, h.id asc limit 1),
          array[its.current]::text[]
        ))[1] as label
      ) st
      group by 1, 2
      order by 1
    `);
    const labels = labelsOf(column);
    const byDay = new Map<string, Record<string, number>>();
    for (const day of daysBetween(from, to)) byDay.set(day, {});
    for (const row of result.rows) {
      const bag = byDay.get(row.day);
      if (bag) bag[row.label ?? 'none'] = (bag[row.label ?? 'none'] ?? 0) + Number(row.n);
    }
    return {
      columnId: column.id,
      from,
      to,
      labels: [...labels.map((l) => ({ id: l.id, label: l.label, color: l.color })), { id: 'none', label: 'No status', color: 'grey' }],
      days: [...byDay.entries()].map(([date, counts]) => ({ date, counts })),
    };
  }

  /** Cycle and lead time of items finished in the range: distribution, percentiles and per-item rows. */
  async cycleTime(auth: AuthContext, boardId: string, query: { from?: string; to?: string; columnId?: string }) {
    await this.ctx.visibleBoard(auth, boardId);
    const column = await this.reportColumn(boardId, query.columnId);
    const tz = await this.tz(auth.accountId);
    const { from, to } = range(query.from, query.to, tz);
    const workflow = await loadWorkflow(this.db, column);
    const labels = labelsOf(column);
    const done = new Set(doneLabelsOf(workflow, labels));
    const initial = new Set(workflow?.initialLabelIds ?? []);
    const timelines = await this.loadTimelines(this.db, column.id, { boardId, withHistoryOnly: true });
    const fromAt = zonedTimeToUtc(from, '00:00', tz).getTime();
    const toAt = zonedTimeToUtc(dayKey(new Date(new Date(`${to}T00:00:00.000Z`).getTime() + DAY_MS)), '00:00', tz).getTime();
    const finished = [...timelines.values()]
      .map((t) => flowTimes(t, initial, done))
      .filter((f) => f.doneAt && f.doneAt.getTime() >= fromAt && f.doneAt.getTime() < toAt);
    const names = finished.length
      ? await this.db
          .select({ id: items.id, name: items.name, serial: items.serial })
          .from(items)
          .where(inArray(items.id, finished.map((f) => f.itemId)))
      : [];
    const nameById = new Map(names.map((n) => [n.id, n]));
    return {
      columnId: column.id,
      from,
      to,
      initialLabelIds: [...initial],
      doneLabelIds: [...done],
      cycle: distribution(finished.flatMap((f) => (f.cycleMs === null ? [] : [f.cycleMs]))),
      lead: distribution(finished.flatMap((f) => (f.leadMs === null ? [] : [f.leadMs]))),
      items: finished
        .sort((a, b) => a.doneAt!.getTime() - b.doneAt!.getTime())
        .map((f) => ({
          itemId: f.itemId,
          name: nameById.get(f.itemId)?.name ?? '',
          serial: nameById.get(f.itemId)?.serial ?? null,
          createdAt: f.createdAt.toISOString(),
          startedAt: f.startedAt?.toISOString() ?? null,
          doneAt: f.doneAt!.toISOString(),
          cycleDays: f.cycleMs === null ? null : Math.round((f.cycleMs / DAY_MS) * 100) / 100,
          leadDays: f.leadMs === null ? null : Math.round((f.leadMs / DAY_MS) * 100) / 100,
        })),
    };
  }

  /** Items created vs resolved (moved into a done label from a not-done one) per day, with the open trend. */
  async createdVsResolved(auth: AuthContext, boardId: string, query: { from?: string; to?: string; columnId?: string; groupBy?: 'day' | 'month' | 'quarter' }) {
    await this.ctx.visibleBoard(auth, boardId);
    const column = await this.reportColumn(boardId, query.columnId);
    const tz = await this.tz(auth.accountId);
    const { from, to } = range(query.from, query.to, tz);
    const done = doneLabelsOf(await loadWorkflow(this.db, column), labelsOf(column));
    const doneArray = sql`array[${sql.join(done.length ? done.map((d) => sql`${d}`) : [sql`''`], sql`, `)}]::text[]`;
    const result = await this.db.execute<{ day: string; created: number; resolved: number }>(sql`
      with days as (
        select d::date as day from generate_series(${from}::date, ${to}::date, interval '1 day') d
      ),
      created as (
        select (i.created_at at time zone ${tz})::date as day, count(*)::int as n
        from ${items} i
        where i.board_id = ${boardId} and i.parent_item_id is null and i.trashed_at is null
          and i.created_at >= (${from}::date::timestamp at time zone ${tz})
          and i.created_at < ((${to}::date + 1)::timestamp at time zone ${tz})
        group by 1
      ),
      resolved as (
        select (h.changed_at at time zone ${tz})::date as day, count(*)::int as n
        from ${itemStatusHistory} h
        join ${items} i on i.id = h.item_id and i.trashed_at is null and i.parent_item_id is null
        where h.column_id = ${column.id}
          and h.to_label_id = any(${doneArray})
          and (h.from_label_id is null or not (h.from_label_id = any(${doneArray})))
          and h.changed_at >= (${from}::date::timestamp at time zone ${tz})
          and h.changed_at < ((${to}::date + 1)::timestamp at time zone ${tz})
        group by 1
      )
      select to_char(days.day, 'YYYY-MM-DD') as day, coalesce(c.n, 0) as created, coalesce(r.n, 0) as resolved
      from days left join created c on c.day = days.day left join resolved r on r.day = days.day
      order by 1
    `);
    let createdTotal = 0;
    let resolvedTotal = 0;
    const days = result.rows.map((r) => {
      createdTotal += Number(r.created);
      resolvedTotal += Number(r.resolved);
      return {
        date: r.day,
        created: Number(r.created),
        resolved: Number(r.resolved),
        cumulativeCreated: createdTotal,
        cumulativeResolved: resolvedTotal,
      };
    });
    const base = { columnId: column.id, from, to, doneLabelIds: done, totals: { created: createdTotal, resolved: resolvedTotal }, days };
    if (query.groupBy !== 'month' && query.groupBy !== 'quarter') return base;
    // Ethiopian-calendar organisations roll up by EC month / EFY quarter.
    const calendar = (await this.settings?.calendarFor(auth.accountId)) ?? 'gregorian';
    return { ...base, calendar, groupBy: query.groupBy, periods: groupDaysByPeriod(days, calendar, query.groupBy) };
  }

  // ---------------------------------------------------------------- shared

  /**
   * Status timelines of items on one status column: creation time, current
   * label and every recorded change, ascending.
   */
  async loadTimelines(
    exec: Executor,
    columnId: string,
    scope: { itemIds?: string[]; boardId?: string; withHistoryOnly?: boolean },
  ): Promise<Map<string, ItemTimeline>> {
    const where = scope.itemIds
      ? scope.itemIds.length
        ? inArray(items.id, scope.itemIds)
        : sql`false`
      : and(eq(items.boardId, scope.boardId!), isNull(items.parentItemId), isNull(items.trashedAt));
    const itemRows = await exec
      .select({ id: items.id, createdAt: items.createdAt, value: columnValues.value })
      .from(items)
      .leftJoin(columnValues, and(eq(columnValues.itemId, items.id), eq(columnValues.columnId, columnId)))
      .where(where);
    const ids = itemRows.map((r) => r.id);
    const history = ids.length
      ? await exec
          .select()
          .from(itemStatusHistory)
          .where(and(eq(itemStatusHistory.columnId, columnId), inArray(itemStatusHistory.itemId, ids)))
          .orderBy(asc(itemStatusHistory.changedAt), asc(itemStatusHistory.id))
      : [];
    const out = new Map<string, ItemTimeline>();
    for (const row of itemRows) {
      out.set(row.id, { itemId: row.id, createdAt: row.createdAt, current: labelIdOf(row.value as Record<string, unknown> | null), events: [] });
    }
    for (const h of history) out.get(h.itemId)?.events.push({ at: h.changedAt, from: h.fromLabelId, to: h.toLabelId });
    if (scope.withHistoryOnly) for (const [id, t] of out) if (!t.events.length) out.delete(id);
    return out;
  }

  private async reportColumn(boardId: string, columnId?: string) {
    if (columnId) {
      const [column] = await this.db
        .select()
        .from(columns)
        .where(and(eq(columns.id, columnId), eq(columns.boardId, boardId), eq(columns.type, 'status')))
        .limit(1);
      if (!column) throw new NotFoundException('Status column not found on this board');
      return column;
    }
    const column = await primaryStatusColumn(this.db, boardId, await loadAgileSettings(this.db, boardId));
    if (!column) throw new BadRequestException('This board has no status column to report on');
    return column;
  }

  async visibleSprint(auth: AuthContext, sprintId: string): Promise<SprintRow> {
    const [row] = await this.db
      .select({ sprint: sprints })
      .from(sprints)
      .innerJoin(boards, eq(sprints.boardId, boards.id))
      .where(and(eq(sprints.id, sprintId), eq(boards.accountId, auth.accountId)))
      .limit(1);
    if (!row) throw new NotFoundException('Sprint not found');
    await this.ctx.visibleBoard(auth, row.sprint.boardId);
    return row.sprint;
  }
}

export function presentSprintRef(sprint: SprintRow) {
  return {
    id: sprint.id,
    name: sprint.name,
    state: sprint.state,
    startDate: sprint.startDate,
    endDate: sprint.endDate,
    startedAt: sprint.startedAt?.toISOString() ?? null,
    completedAt: sprint.completedAt?.toISOString() ?? null,
  };
}

/** Defaults to the last 30 days; refuses ranges over a year or reversed ones. */
function range(from?: string, to?: string, tz = 'UTC'): { from: string; to: string } {
  const end = to ?? localDateIn(new Date(), tz);
  const start = from ?? dayKey(new Date(new Date(`${end}T00:00:00.000Z`).getTime() - 29 * DAY_MS));
  if (start > end) throw new BadRequestException('from must not be after to');
  if (daysBetween(start, end).length > MAX_RANGE_DAYS) throw new BadRequestException(`A report range may span at most ${MAX_RANGE_DAYS} days`);
  return { from: start, to: end };
}
