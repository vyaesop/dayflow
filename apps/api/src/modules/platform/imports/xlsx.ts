import ExcelJS from 'exceljs';
import { Readable } from 'node:stream';
import type { CsvRow } from './csv';

/**
 * Streams the rows of the first worksheet of an .xlsx file as strings,
 * without loading the whole workbook (exceljs streaming reader). Dates
 * become `YYYY-MM-DD` (or `YYYY-MM-DD HH:mm` when they carry a time),
 * hyperlinks their text, formulas their cached result.
 */
export async function* readXlsxRows(source: Readable | Buffer): AsyncGenerator<CsvRow> {
  // Uploads are size-capped (IMPORT_MAX_BYTES), so the compressed bytes are
  // buffered; rows are still parsed incrementally by the streaming reader.
  let input: Buffer;
  if (Buffer.isBuffer(source)) input = source;
  else {
    const chunks: Buffer[] = [];
    for await (const chunk of source) chunks.push(Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk));
    input = Buffer.concat(chunks);
  }
  const stream = Readable.from([input]);
  const reader = new ExcelJS.stream.xlsx.WorkbookReader(stream, {
    worksheets: 'emit',
    sharedStrings: 'cache',
    hyperlinks: 'ignore',
    styles: 'cache', // needed to recognise date-formatted numbers as dates
    entries: 'ignore',
  });
  let yielded = false;
  try {
    for await (const sheet of reader) {
      for await (const row of sheet) {
        yielded = true;
        yield { line: row.number, cells: rowCells(row.values) };
      }
      return; // first worksheet only
    }
  } catch (err) {
    // The streaming reader depends on the zip entry order (some writers put
    // worksheets before workbook.xml). Files are size-capped, so fall back to
    // a full in-memory read when nothing was streamed yet.
    if (yielded) throw err;
    const workbook = new ExcelJS.Workbook();
    await workbook.xlsx.load(input as never);
    void err;
    const sheet = workbook.worksheets[0];
    if (!sheet) return;
    for (let n = 1; n <= sheet.rowCount; n++) yield { line: n, cells: rowCells(sheet.getRow(n).values) };
  }
}

function rowCells(raw: unknown): string[] {
  const values = (Array.isArray(raw) ? raw : []) as unknown[];
  const cells: string[] = [];
  for (let i = 1; i < values.length; i++) cells.push(cellToString(values[i]));
  while (cells.length && cells[cells.length - 1] === '') cells.pop();
  return cells;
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
