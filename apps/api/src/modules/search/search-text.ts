/**
 * Pure helpers behind full-text search: turning what someone typed into the
 * pieces of a tsquery, and `ts_headline` output into highlight ranges.
 */

/** Marks wrapped around matches by `ts_headline`; control characters never occur in user text. */
export const HL_START = '\u0002';
export const HL_STOP = '\u0003';

export interface Highlight {
  /** The text with the marks removed. */
  text: string;
  /** Matched spans as [start, end) UTF-16 offsets into `text`. */
  ranges: Array<[number, number]>;
}

export interface ParsedQuery {
  /** Handed to `websearch_to_tsquery` (quoted phrases, `or`, `-exclusions`); may be empty. */
  websearch: string;
  /**
   * The last word when it is still being typed, matched as a prefix
   * (`'word':*`), already reduced to characters that are safe inside a
   * quoted tsquery lexeme. Null when the query ends in a phrase, an
   * exclusion or an operator.
   */
  prefix: string | null;
}

const TSQUERY_SPECIALS = /['\\:&|!()<>*]/g;

/**
 * Splits a query into a websearch part and a prefix word, so "launch pl"
 * finds "Launch plan" while the user is still typing — `websearch_to_tsquery`
 * alone only matches whole words.
 */
export function parseSearchQuery(raw: string): ParsedQuery {
  const query = raw.trim().replace(/\s+/g, ' ');
  if (!query) return { websearch: '', prefix: null };
  // An unbalanced quote means the user is mid-phrase; leave it all to websearch.
  const quotes = (query.match(/"/g) ?? []).length;
  if (query.endsWith('"') || quotes % 2 === 1) return { websearch: query, prefix: null };
  const match = /(^|\s)([^\s"]+)$/.exec(query);
  if (!match) return { websearch: query, prefix: null };
  const word = match[2];
  if (word.startsWith('-') || word.toLowerCase() === 'or') return { websearch: query, prefix: null };
  const prefix = word.replace(TSQUERY_SPECIALS, '');
  if (!prefix) return { websearch: query, prefix: null };
  return { websearch: query.slice(0, query.length - word.length).trim(), prefix };
}

/** `'word':*` for `to_tsquery`. */
export function prefixLexeme(prefix: string): string {
  return `'${prefix}':*`;
}

/** Strips `ts_headline` marks into plain text plus ranges. */
export function parseHeadline(marked: string): Highlight {
  const ranges: Array<[number, number]> = [];
  let text = '';
  let start = -1;
  for (const ch of marked) {
    if (ch === HL_START) {
      start = text.length;
    } else if (ch === HL_STOP) {
      if (start >= 0 && text.length > start) ranges.push([start, text.length]);
      start = -1;
    } else {
      text += ch;
    }
  }
  return { text, ranges };
}

/**
 * Highlights for a fuzzy (trigram) hit, where Postgres found no lexeme to
 * mark: every case-insensitive occurrence of a query word in `text`.
 */
export function highlightWords(text: string, query: string): Highlight {
  const words = fold(query)
    .split(/[\s"]+/)
    .map((w) => w.replace(/^-/, ''))
    .filter((w) => w.length >= 2 && w !== 'or');
  const lower = fold(text);
  const ranges: Array<[number, number]> = [];
  // toLowerCase can change length for a few characters; only trust offsets when it does not.
  if (lower.length === text.length) {
    for (const word of words) {
      let from = 0;
      for (;;) {
        const at = lower.indexOf(word, from);
        if (at === -1) break;
        ranges.push([at, at + word.length]);
        from = at + word.length;
      }
    }
  }
  ranges.sort((a, b) => a[0] - b[0]);
  const merged: Array<[number, number]> = [];
  for (const r of ranges) {
    const last = merged[merged.length - 1];
    if (last && r[0] <= last[1]) last[1] = Math.max(last[1], r[1]);
    else merged.push([r[0], r[1]]);
  }
  return { text, ranges: merged };
}

/**
 * Lower-cased with accents dropped, one UTF-16 unit per input unit where
 * possible ("Zoë" → "zoe"), so offsets found in the folded text apply to the
 * original. Matches the `unaccent` folding search does in SQL.
 */
export function fold(value: string): string {
  let out = '';
  for (const ch of value) {
    const base = ch.length === 1 ? ch.normalize('NFD').charAt(0) : ch;
    out += base;
  }
  return out.toLowerCase();
}

/** A highlight from `ts_headline` output, falling back to word matching when nothing was marked. */
export function toHighlight(marked: string | null, plain: string, query: string): Highlight {
  if (marked) {
    const parsed = parseHeadline(marked);
    if (parsed.ranges.length) return parsed;
  }
  return highlightWords(plain, query);
}
