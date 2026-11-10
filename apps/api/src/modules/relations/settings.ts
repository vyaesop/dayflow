import { BadRequestException } from '@nestjs/common';
import { parse, FormulaSyntaxError, MAX_FORMULA_LENGTH } from './formula/parser';
import { MIRROR_AGGREGATIONS, type MirrorKind } from './mirror';

/**
 * Shape-level validation of the relation/computed column settings — pure.
 * Checks that need the database (boards exist and are visible, referenced
 * columns exist, formula references and cycles) run afterwards in
 * `RelationSettingsService`.
 */

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export const DEPENDENCY_MODES = ['none', 'flexible', 'strict'] as const;
export type DependencyMode = (typeof DEPENDENCY_MODES)[number];

export const MAX_CONNECTED_BOARDS = 10;
export const MAX_LINKS_PER_CELL = 200;

function rec(v: unknown): Record<string, unknown> | null {
  return typeof v === 'object' && v !== null && !Array.isArray(v) ? (v as Record<string, unknown>) : null;
}

function uuid(v: unknown, field: string): string {
  if (typeof v !== 'string' || !UUID.test(v)) throw new BadRequestException(`${field} must be a uuid`);
  return v.toLowerCase();
}

/** Normalised settings for one of the relation/computed types; null for any other type. */
export function normalizeRelationSettings(type: string, input: Record<string, unknown>): Record<string, unknown> | null {
  switch (type) {
    case 'dependency': {
      const mode = input.mode ?? 'flexible';
      if (!DEPENDENCY_MODES.includes(mode as DependencyMode)) {
        throw new BadRequestException(`mode must be one of ${DEPENDENCY_MODES.join(', ')}`);
      }
      const out: Record<string, unknown> = { mode };
      if (input.dateColumnId !== undefined && input.dateColumnId !== null) out.dateColumnId = uuid(input.dateColumnId, 'dateColumnId');
      return out;
    }

    case 'connect_boards': {
      const raw = input.boardIds ?? [];
      if (!Array.isArray(raw)) throw new BadRequestException('boardIds must be an array of board ids');
      const boardIds = [...new Set(raw.map((id, i) => uuid(id, `boardIds[${i}]`)))];
      if (boardIds.length > MAX_CONNECTED_BOARDS) {
        throw new BadRequestException(`A connect column may link at most ${MAX_CONNECTED_BOARDS} boards`);
      }
      const out: Record<string, unknown> = { boardIds };
      if (input.pairedColumnId !== undefined && input.pairedColumnId !== null) {
        out.pairedColumnId = uuid(input.pairedColumnId, 'pairedColumnId');
      }
      if (input.twoWay === true) out.twoWay = true;
      if (input.allowMultiple === false) out.allowMultiple = false;
      return out;
    }

    case 'mirror': {
      const out: Record<string, unknown> = {};
      if (input.connectColumnId !== undefined && input.connectColumnId !== null) {
        out.connectColumnId = uuid(input.connectColumnId, 'connectColumnId');
      }
      const targets = rec(input.targets) ?? {};
      const normalized: Record<string, string> = {};
      for (const [boardId, columnId] of Object.entries(targets)) {
        normalized[uuid(boardId, 'targets key')] = uuid(columnId, `targets.${boardId}`);
      }
      out.targets = normalized;
      if (input.aggregation !== undefined && input.aggregation !== null) {
        const all = new Set(Object.values(MIRROR_AGGREGATIONS).flat());
        if (typeof input.aggregation !== 'string' || !all.has(input.aggregation)) {
          throw new BadRequestException(`aggregation must be one of ${[...all].join(', ')}`);
        }
        out.aggregation = input.aggregation;
      }
      return out;
    }

    case 'formula': {
      const formula = input.formula ?? '';
      if (typeof formula !== 'string') throw new BadRequestException('formula must be a string');
      if (formula.length > MAX_FORMULA_LENGTH) {
        throw new BadRequestException(`formula must be at most ${MAX_FORMULA_LENGTH} characters`);
      }
      if (formula.trim()) {
        try {
          parse(formula);
        } catch (e) {
          if (e instanceof FormulaSyntaxError) throw new BadRequestException(`Formula error: ${e.message}`);
          throw e;
        }
      }
      return { formula: formula.trim() };
    }

    case 'progress': {
      const raw = input.columns ?? [];
      if (!Array.isArray(raw)) throw new BadRequestException('columns must be an array of {columnId, weight}');
      if (raw.length > 20) throw new BadRequestException('A progress column may track at most 20 status columns');
      const seen = new Set<string>();
      const columns = raw.map((entry, i) => {
        const e = rec(entry);
        if (!e) throw new BadRequestException(`columns[${i}] must be an object`);
        const columnId = uuid(e.columnId, `columns[${i}].columnId`);
        if (seen.has(columnId)) throw new BadRequestException('Each status column may be listed once');
        seen.add(columnId);
        const weight = e.weight ?? 1;
        if (typeof weight !== 'number' || !Number.isFinite(weight) || weight <= 0 || weight > 1000) {
          throw new BadRequestException(`columns[${i}].weight must be a number between 0 and 1000`);
        }
        return { columnId, weight };
      });
      return { columns };
    }

    case 'time_tracking':
      return {};

    default:
      return null;
  }
}

export function defaultRelationSettings(type: string): Record<string, unknown> | null {
  switch (type) {
    case 'dependency':
      return { mode: 'flexible' };
    case 'connect_boards':
      return { boardIds: [] };
    case 'mirror':
      return { targets: {} };
    case 'formula':
      return { formula: '' };
    case 'progress':
      return { columns: [] };
    case 'time_tracking':
      return {};
    default:
      return null;
  }
}

export function isMirrorKind(v: unknown): v is MirrorKind {
  return v === 'number' || v === 'status' || v === 'date' || v === 'people' || v === 'text';
}
