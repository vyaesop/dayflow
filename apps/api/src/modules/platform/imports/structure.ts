import type { CsvRow } from './csv';

/**
 * Turns raw rows into the import's logical structure.
 *
 * - `tabular` (CSV, plain Excel, Jira CSV): the first non-empty row is the
 *   header, every later non-empty row a record.
 * - `monday` (monday.com Excel export): see {@link mondayStructure}.
 */
export interface SourceRecord {
  /** 1-based line/row number in the file (for error reports). */
  line: number;
  /** Aligned to `headers` (items) or `subHeaders` (explicit subitems). */
  cells: string[];
  /** Explicit structure from the file layout (monday exports). */
  kind?: 'item' | 'subitem';
  group?: string;
  parentLine?: number;
}

export type StructureEvent =
  | { type: 'board'; name: string }
  | { type: 'headers'; headers: string[] }
  | { type: 'subheaders'; headers: string[] }
  | { type: 'record'; record: SourceRecord }
  | { type: 'warning'; line: number; message: string };

export async function* tabularStructure(rows: AsyncIterable<CsvRow>): AsyncGenerator<StructureEvent> {
  let headers: string[] | null = null;
  for await (const row of rows) {
    if (row.cells.every((c) => c.trim() === '')) continue;
    if (!headers) {
      headers = dedupeHeaders(row.cells.map((c) => c.trim()));
      yield { type: 'headers', headers };
      continue;
    }
    yield { type: 'record', record: { line: row.line, cells: row.cells } };
  }
}

/** Blank and repeated header names get a suffix so every column is addressable (`Labels`, `Labels (2)`). */
export function dedupeHeaders(headers: string[]): string[] {
  const counts = new Map<string, number>();
  return headers.map((h, i) => {
    const base = h || `Column ${i + 1}`;
    const n = (counts.get(base) ?? 0) + 1;
    counts.set(base, n);
    return n === 1 ? base : `${base} (${n})`;
  });
}

const NAME_HEADER = /^(name|item|item name|items)$/i;
const SUBITEMS_HEADER = /^subitems?$/i;

function nonEmpty(cells: string[]): number {
  return cells.filter((c) => c.trim() !== '').length;
}

/**
 * monday.com "Export board to Excel" layout:
 *
 * ```
 * Board name                                   ← single cell, first row
 * (optional description row / blank)
 * Group title                                  ← single cell, followed by a header row
 * Name | Subitems | Person | Status | Date     ← item header row (first cell "Name")
 * Item 1 | Sub A, Sub B | Ann | Done | …
 * Subitems | Name | Owner | Status             ← subitem header row (first cell "Subitems")
 *          | Sub A | Bob | Working on it       ← subitem rows: first cell empty
 *          | Sub B | …
 * Item 2 | …
 *                                              ← blank row(s)
 * Next group title
 * Name | …
 * ```
 *
 * A single-cell row is a group title when the next non-blank row is a
 * header row, otherwise an item that only has a name. Footer rows (first
 * cell empty outside a subitem block, e.g. column summaries) are skipped.
 * Later header rows are aligned to the first one by column name.
 */
export async function* mondayStructure(rows: AsyncIterable<CsvRow>): AsyncGenerator<StructureEvent> {
  let boardNamed = false;
  let headers: string[] | null = null;
  let subHeaders: string[] | null = null;
  let align: number[] | null = null; // current header positions → first-header positions
  let subAlign: number[] | null = null;
  let group: string | undefined;
  let pending: CsvRow | null = null;
  let inSub = false;
  let lastItemLine: number | undefined;

  const alignTo = (base: string[], current: string[]): number[] => {
    const lookup = new Map(base.map((h, i) => [h.toLowerCase(), i]));
    return current.map((h) => lookup.get(h.trim().toLowerCase()) ?? -1);
  };
  const realign = (cells: string[], map: number[] | null, width: number): string[] => {
    if (!map) return cells;
    const out = new Array<string>(width).fill('');
    map.forEach((target, i) => {
      if (target >= 0 && i < cells.length) out[target] = cells[i];
    });
    return out;
  };

  function* flushPendingAsItem(): Generator<StructureEvent> {
    if (!pending) return;
    if (headers) {
      lastItemLine = pending.line;
      yield { type: 'record', record: { line: pending.line, cells: [pending.cells.find((c) => c.trim()) ?? ''], kind: 'item', group } };
    }
    pending = null;
  }

  for await (const row of rows) {
    const cells = row.cells.map((c) => c ?? '');
    const filled = nonEmpty(cells);
    if (filled === 0) {
      inSub = false;
      continue;
    }

    // Item header row
    if (NAME_HEADER.test((cells[0] ?? '').trim())) {
      if (pending) {
        group = pending.cells.find((c) => c.trim())!.trim();
        pending = null;
      }
      const current = dedupeHeaders(trimTrailing(cells).map((c) => c.trim()));
      if (!headers) {
        headers = current;
        yield { type: 'headers', headers };
        align = null;
      } else {
        align = alignTo(headers, current);
        if (align.some((a) => a < 0)) yield { type: 'warning', line: row.line, message: 'Columns not present in the first group were ignored' };
      }
      inSub = false;
      continue;
    }

    // Subitem header row: "Subitems | Name | …" (or blank first cell + "Subitems")
    const subHeaderAt = SUBITEMS_HEADER.test((cells[0] ?? '').trim()) && filled >= 2 ? 1 : (cells[0] ?? '').trim() === '' && SUBITEMS_HEADER.test((cells[1] ?? '').trim()) && filled >= 2 ? 2 : 0;
    if (subHeaderAt && headers) {
      yield* flushPendingAsItem();
      const current = dedupeHeaders(trimTrailing(cells.slice(subHeaderAt)).map((c) => c.trim()));
      if (!subHeaders) {
        subHeaders = current;
        yield { type: 'subheaders', headers: subHeaders };
        subAlign = null;
      } else {
        subAlign = alignTo(subHeaders, current);
      }
      inSub = true;
      continue;
    }

    if (inSub && (cells[0] ?? '').trim() === '' && subHeaders) {
      const offset = 1;
      yield {
        type: 'record',
        record: {
          line: row.line,
          cells: realign(cells.slice(offset), subAlign, subHeaders.length),
          kind: 'subitem',
          group,
          parentLine: lastItemLine,
        },
      };
      continue;
    }
    inSub = false;

    if (filled === 1 && (cells[0] ?? '').trim() !== '') {
      if (!boardNamed && !headers) {
        boardNamed = true;
        yield { type: 'board', name: cells[0].trim() };
        continue;
      }
      yield* flushPendingAsItem();
      pending = row;
      continue;
    }

    yield* flushPendingAsItem();
    if (!headers) continue; // description rows before the first table
    if ((cells[0] ?? '').trim() === '') continue; // summary/footer rows
    lastItemLine = row.line;
    yield { type: 'record', record: { line: row.line, cells: realign(cells, align, headers.length), kind: 'item', group } };
  }
  yield* flushPendingAsItem();
}

function trimTrailing(cells: string[]): string[] {
  const out = [...cells];
  while (out.length && out[out.length - 1].trim() === '') out.pop();
  return out;
}

/** True when the first rows look like a monday.com export rather than a plain table. */
export function looksLikeMonday(firstRows: string[][]): boolean {
  const rows = firstRows.filter((r) => nonEmpty(r) > 0).slice(0, 12);
  if (rows.length < 3) return false;
  if (nonEmpty(rows[0]) !== 1) return false;
  for (let i = 1; i < rows.length; i++) {
    if (NAME_HEADER.test((rows[i][0] ?? '').trim()) && nonEmpty(rows[i - 1]) === 1) return true;
  }
  return false;
}
