import type { Readable } from 'node:stream';
import { parseCsv, type CsvRow } from './csv';
import type { ImportSource } from './mapping';
import { mondayStructure, tabularStructure, type StructureEvent } from './structure';
import { readXlsxRows } from './xlsx';

export type FileFormat = 'csv' | 'xlsx';

export function formatOf(source: ImportSource): FileFormat {
  return source === 'xlsx' || source === 'monday' ? 'xlsx' : 'csv';
}

/** Raw rows of a CSV or XLSX byte stream. */
export function rawRows(format: FileFormat, input: Readable | Buffer): AsyncGenerator<CsvRow> {
  if (format === 'xlsx') return readXlsxRows(input);
  return parseCsv(Buffer.isBuffer(input) ? [input] : (input as AsyncIterable<Buffer>));
}

/** Structure events (headers, records, …) for a source. */
export function structureOf(source: ImportSource, input: Readable | Buffer): AsyncGenerator<StructureEvent> {
  const rows = rawRows(formatOf(source), input);
  return source === 'monday' ? mondayStructure(rows) : tabularStructure(rows);
}

export interface SampledStructure {
  boardName?: string;
  headers: string[];
  subHeaders: string[];
  records: Array<import('./structure').SourceRecord>;
  warnings: string[];
  truncated: boolean;
}

/** Reads up to `limit` records (for previews), then stops reading. */
export async function sampleStructure(events: AsyncGenerator<StructureEvent>, limit: number): Promise<SampledStructure> {
  const out: SampledStructure = { headers: [], subHeaders: [], records: [], warnings: [], truncated: false };
  for await (const event of events) {
    if (event.type === 'board') out.boardName = event.name;
    else if (event.type === 'headers') out.headers = event.headers;
    else if (event.type === 'subheaders') out.subHeaders = event.headers;
    else if (event.type === 'warning') out.warnings.push(`Row ${event.line}: ${event.message}`);
    else {
      out.records.push(event.record);
      if (out.records.length >= limit) {
        out.truncated = true;
        await events.return(undefined);
        break;
      }
    }
  }
  return out;
}

/** First rows as plain cell arrays (for format sniffing). */
export async function firstRows(format: FileFormat, input: Buffer, limit: number): Promise<string[][]> {
  const out: string[][] = [];
  const rows = rawRows(format, input);
  for await (const row of rows) {
    out.push(row.cells);
    if (out.length >= limit) {
      await rows.return(undefined);
      break;
    }
  }
  return out;
}
