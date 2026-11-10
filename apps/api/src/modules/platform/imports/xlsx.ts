import ExcelJS from 'exceljs';
import { Readable } from 'node:stream';
import type { CsvRow } from './csv';

/**
 * Streams the rows of the first worksheet of an .xlsx file as strings,
 * without loading the whole workbook (exceljs streaming reader). Dates
 * become `YYYY-MM-DD` (or `YYYY-MM-DD HH:mm` when they carry a time),
 * hyperlinks their text, formulas their cached result.
 */
export async function* readXlsxRows(input: Readable | Buffer): AsyncGenerator<CsvRow> {
  const stream = Buffer.isBuffer(input) ? Readable.from([input]) : input;
  const reader = new ExcelJS.stream.xlsx.WorkbookReader(stream, {
    worksheets: 'emit',
    sharedStrings: 'cache',
    hyperlinks: 'ignore',
    styles: 'cache', // needed to recognise date-formatted numbers as dates
    entries: 'ignore',
  });
  for await (const sheet of reader) {
    for await (const row of sheet) {
      const values = (row.values ?? []) as unknown[];
      const cells: string[] = [];
      for (let i = 1; i < values.length; i++) cells.push(cellToString(values[i]));
      while (cells.length && cells[cells.length - 1] === '') cells.pop();
      if (cells.length === 0) {
        yield { line: row.number, cells: [] };
        continue;
      }
      yield { line: row.number, cells };
    }
    return; // first worksheet only
  }
}

export function cellToString(value: unknown): string {
  if (value === null || value === undefined) return '';
  if (value instanceof Date) return formatDate(value);
  if (typeof value === 'string') return value;
  if (typeof value === 'number' || typeof value === 'boolean') return String(value);
  if (typeof value === 'object') {
    const v = value as Record<string, unknown>;
    if (Array.isArray(v.richText)) return (v.richText as Array<{ text?: string }>).map((r) => r.text ?? '').join('');
    if ('result' in v) return cellToString(v.result);
    if (typeof v.text === 'string') return v.text;
    if ('text' in v) return cellToString(v.text);
    if ('error' in v) return '';
  }
  return String(value);
}

function formatDate(d: Date): string {
  const iso = d.toISOString();
  const date = iso.slice(0, 10);
  const time = iso.slice(11, 16);
  return time === '00:00' ? date : `${date} ${time}`;
}
