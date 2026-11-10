/**
 * Streaming RFC 4180 CSV parser: quoted fields with embedded delimiters,
 * quotes ("") and newlines, CRLF/LF/CR line endings, a UTF-8 BOM, and an
 * auto-detected delimiter (comma, semicolon or tab — whichever the header
 * line uses most outside quotes). Works chunk by chunk so a large upload is
 * never held as one string.
 */
export interface CsvRow {
  /** 1-based physical line where the record starts. */
  line: number;
  cells: string[];
}

const CANDIDATES = [',', ';', '\t'] as const;

export function detectDelimiter(sample: string): string {
  const firstLine: string[] = [];
  let inQuotes = false;
  for (const ch of sample) {
    if (ch === '"') inQuotes = !inQuotes;
    else if (!inQuotes && (ch === '\n' || ch === '\r')) break;
    firstLine.push(ch);
  }
  let best: string = ',';
  let bestCount = 0;
  let quoted = false;
  const counts = new Map<string, number>();
  for (const ch of firstLine) {
    if (ch === '"') quoted = !quoted;
    else if (!quoted && (CANDIDATES as readonly string[]).includes(ch)) counts.set(ch, (counts.get(ch) ?? 0) + 1);
  }
  for (const d of CANDIDATES) {
    const n = counts.get(d) ?? 0;
    if (n > bestCount) {
      best = d;
      bestCount = n;
    }
  }
  return best;
}

/** Parses CSV from an async (or sync) sequence of chunks. */
export async function* parseCsv(
  chunks: AsyncIterable<Buffer | string> | Iterable<Buffer | string>,
  options: { delimiter?: string } = {},
): AsyncGenerator<CsvRow> {
  const decoder = new TextDecoder('utf-8');
  let delimiter = options.delimiter;
  let pending = '';
  let first = true;

  let field = '';
  let row: string[] = [];
  let inQuotes = false;
  let quoteSeen = false; // just closed a quote; a following quote is an escaped one
  let line = 1;
  let rowLine = 1;
  let lastWasCR = false;
  let rowHasContent = false;

  function* consume(text: string, final: boolean): Generator<CsvRow> {
    for (let i = 0; i < text.length; i++) {
      const ch = text[i];
      if (lastWasCR) {
        lastWasCR = false;
        if (ch === '\n') continue; // CRLF
      }
      if (inQuotes) {
        if (ch === '"') {
          inQuotes = false;
          quoteSeen = true;
        } else {
          if (ch === '\n' || ch === '\r') line += 1;
          if (ch === '\r') lastWasCR = true;
          field += ch === '\r' ? '\n' : ch;
        }
        continue;
      }
      if (ch === '"') {
        if (quoteSeen) {
          field += '"';
          inQuotes = true;
          quoteSeen = false;
        } else if (field === '') {
          inQuotes = true;
          rowHasContent = true;
        } else {
          field += ch; // stray quote inside an unquoted field: keep it literally
        }
        continue;
      }
      quoteSeen = false;
      if (ch === delimiter) {
        row.push(field);
        field = '';
        rowHasContent = true;
        continue;
      }
      if (ch === '\n' || ch === '\r') {
        if (ch === '\r') lastWasCR = true;
        row.push(field);
        const done = { line: rowLine, cells: row };
        field = '';
        row = [];
        line += 1;
        rowLine = line;
        const blank = !rowHasContent && done.cells.length === 1 && done.cells[0] === '';
        rowHasContent = false;
        if (!blank) yield done;
        continue;
      }
      field += ch;
      rowHasContent = true;
    }
    if (final && (rowHasContent || field !== '' || row.length > 0)) {
      row.push(field);
      yield { line: rowLine, cells: row };
      row = [];
      field = '';
    }
  }

  for await (const chunk of chunks as AsyncIterable<Buffer | string>) {
    let text = typeof chunk === 'string' ? chunk : decoder.decode(chunk, { stream: true });
    if (first) {
      if (text.charCodeAt(0) === 0xfeff) text = text.slice(1);
      pending += text;
      // Wait for a full first line (or 4 KB) before choosing the delimiter.
      if (!/[\r\n]/.test(pending) && pending.length < 4096) continue;
      delimiter ??= detectDelimiter(pending);
      first = false;
      text = pending;
      pending = '';
    }
    yield* consume(text, false);
  }
  if (first) {
    delimiter ??= detectDelimiter(pending);
    yield* consume(pending, false);
  }
  const tail = decoder.decode();
  yield* consume(tail, true);
}

/** Convenience for tests and small inputs. */
export async function parseCsvText(text: string, options?: { delimiter?: string }): Promise<string[][]> {
  const out: string[][] = [];
  for await (const row of parseCsv([text], options)) out.push(row.cells);
  return out;
}
