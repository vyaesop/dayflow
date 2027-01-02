/**
 * Lexer and recursive-descent parser for the formula language. The grammar is
 * documented in docs/api/formulas.md; keep the two in step.
 */

export type BinaryOp = '+' | '-' | '*' | '/' | '^' | '&' | '=' | '<>' | '<' | '<=' | '>' | '>=';

export type Node =
  | { type: 'number'; value: number; start: number; end: number }
  | { type: 'string'; value: string; start: number; end: number }
  | { type: 'boolean'; value: boolean; start: number; end: number }
  | { type: 'ref'; name: string; start: number; end: number }
  | { type: 'unary'; op: '-' | '+'; operand: Node; start: number; end: number }
  | { type: 'binary'; op: BinaryOp; left: Node; right: Node; start: number; end: number }
  | { type: 'call'; name: string; args: Node[]; start: number; end: number };

export class FormulaSyntaxError extends Error {
  constructor(
    message: string,
    readonly position: number,
  ) {
    super(`${message} (at position ${position + 1})`);
  }
}

type TokenType = 'number' | 'string' | 'ref' | 'ident' | 'op' | '(' | ')' | ',' | 'eof';

export interface Token {
  type: TokenType;
  text: string;
  /** Decoded payload: number value, unescaped string, or reference name. */
  value?: string | number;
  start: number;
  end: number;
}

export const MAX_FORMULA_LENGTH = 2000;
const MAX_DEPTH = 64;

const TWO_CHAR_OPS = new Set(['<=', '>=', '<>', '!=', '==']);
const ONE_CHAR_OPS = new Set(['+', '-', '*', '/', '^', '&', '=', '<', '>']);

export function tokenize(source: string): Token[] {
  if (source.length > MAX_FORMULA_LENGTH) {
    throw new FormulaSyntaxError(`A formula may be at most ${MAX_FORMULA_LENGTH} characters`, MAX_FORMULA_LENGTH);
  }
  const tokens: Token[] = [];
  let i = 0;
  while (i < source.length) {
    const ch = source[i];
    if (/\s/.test(ch)) {
      i++;
      continue;
    }
    const start = i;

    if (/[0-9]/.test(ch) || (ch === '.' && /[0-9]/.test(source[i + 1] ?? ''))) {
      const m = /^(\d+(\.\d*)?|\.\d+)([eE][+-]?\d+)?/.exec(source.slice(i))!;
      i += m[0].length;
      tokens.push({ type: 'number', text: m[0], value: Number(m[0]), start, end: i });
      continue;
    }

    if (ch === '"' || ch === "'") {
      const quote = ch;
      let out = '';
      i++;
      let closed = false;
      while (i < source.length) {
        const c = source[i];
        if (c === '\\' && i + 1 < source.length) {
          const next = source[i + 1];
          out += next === 'n' ? '\n' : next === 't' ? '\t' : next;
          i += 2;
          continue;
        }
        if (c === quote) {
          // A doubled quote is an escaped quote, as in spreadsheets.
          if (source[i + 1] === quote) {
            out += quote;
            i += 2;
            continue;
          }
          i++;
          closed = true;
          break;
        }
        out += c;
        i++;
      }
      if (!closed) throw new FormulaSyntaxError('Unterminated text literal', start);
      tokens.push({ type: 'string', text: source.slice(start, i), value: out, start, end: i });
      continue;
    }

    if (ch === '{') {
      let name = '';
      i++;
      let closed = false;
      while (i < source.length) {
        const c = source[i];
        if (c === '\\' && (source[i + 1] === '}' || source[i + 1] === '{' || source[i + 1] === '\\')) {
          name += source[i + 1];
          i += 2;
          continue;
        }
        if (c === '}') {
          i++;
          closed = true;
          break;
        }
        name += c;
        i++;
      }
      if (!closed) throw new FormulaSyntaxError('Unterminated column reference — missing "}"', start);
      if (!name.trim()) throw new FormulaSyntaxError('Empty column reference', start);
      tokens.push({ type: 'ref', text: source.slice(start, i), value: name.trim(), start, end: i });
      continue;
    }

    if (/[A-Za-z_]/.test(ch)) {
      const m = /^[A-Za-z_][A-Za-z0-9_]*/.exec(source.slice(i))!;
      i += m[0].length;
      tokens.push({ type: 'ident', text: m[0], start, end: i });
      continue;
    }

    const two = source.slice(i, i + 2);
    if (TWO_CHAR_OPS.has(two)) {
      i += 2;
      tokens.push({ type: 'op', text: two === '!=' ? '<>' : two === '==' ? '=' : two, start, end: i });
      continue;
    }
    if (ONE_CHAR_OPS.has(ch)) {
      i++;
      tokens.push({ type: 'op', text: ch, start, end: i });
      continue;
    }
    if (ch === '(' || ch === ')' || ch === ',') {
      i++;
      tokens.push({ type: ch, text: ch, start, end: i });
      continue;
    }
    if (ch === ';') {
      // Some locales separate arguments with semicolons.
      i++;
      tokens.push({ type: ',', text: ',', start, end: i });
      continue;
    }
    throw new FormulaSyntaxError(`Unexpected character "${ch}"`, start);
  }
  tokens.push({ type: 'eof', text: '', start: source.length, end: source.length });
  return tokens;
}

/** Parses a formula into an AST. Throws `FormulaSyntaxError`. */
export function parse(source: string): Node {
  const tokens = tokenize(source);
  let pos = 0;
  let depth = 0;

  const peek = () => tokens[pos];
  const next = () => tokens[pos++];
  const isOp = (...ops: string[]) => peek().type === 'op' && ops.includes(peek().text);

  const enter = () => {
    if (++depth > MAX_DEPTH) throw new FormulaSyntaxError('Formula is nested too deeply', peek().start);
  };

  function expression(): Node {
    enter();
    const node = comparison();
    depth--;
    return node;
  }

  function comparison(): Node {
    let left = concat();
    while (isOp('=', '<>', '<', '<=', '>', '>=')) {
      const op = next().text as BinaryOp;
      const right = concat();
      left = { type: 'binary', op, left, right, start: left.start, end: right.end };
    }
    return left;
  }

  function concat(): Node {
    let left = additive();
    while (isOp('&')) {
      next();
      const right = additive();
      left = { type: 'binary', op: '&', left, right, start: left.start, end: right.end };
    }
    return left;
  }

  function additive(): Node {
    let left = multiplicative();
    while (isOp('+', '-')) {
      const op = next().text as BinaryOp;
      const right = multiplicative();
      left = { type: 'binary', op, left, right, start: left.start, end: right.end };
    }
    return left;
  }

  function multiplicative(): Node {
    let left = unary();
    while (isOp('*', '/')) {
      const op = next().text as BinaryOp;
      const right = unary();
      left = { type: 'binary', op, left, right, start: left.start, end: right.end };
    }
    return left;
  }

  function unary(): Node {
    if (isOp('-', '+')) {
      enter();
      const tok = next();
      const operand = unary();
      depth--;
      return { type: 'unary', op: tok.text as '-' | '+', operand, start: tok.start, end: operand.end };
    }
    return power();
  }

  function power(): Node {
    const base = primary();
    if (isOp('^')) {
      next();
      enter();
      // Right-associative, and the exponent may carry a sign: 2^-1.
      const exponent = unary();
      depth--;
      return { type: 'binary', op: '^', left: base, right: exponent, start: base.start, end: exponent.end };
    }
    return base;
  }

  function primary(): Node {
    const tok = peek();
    switch (tok.type) {
      case 'number':
        next();
        return { type: 'number', value: tok.value as number, start: tok.start, end: tok.end };
      case 'string':
        next();
        return { type: 'string', value: tok.value as string, start: tok.start, end: tok.end };
      case 'ref':
        next();
        return { type: 'ref', name: tok.value as string, start: tok.start, end: tok.end };
      case '(': {
        next();
        const inner = expression();
        const close = next();
        if (close.type !== ')') throw new FormulaSyntaxError('Expected ")"', close.start);
        return { ...inner, start: tok.start, end: close.end };
      }
      case 'ident': {
        next();
        const upper = tok.text.toUpperCase();
        if (peek().type !== '(') {
          if (upper === 'TRUE' || upper === 'FALSE') {
            return { type: 'boolean', value: upper === 'TRUE', start: tok.start, end: tok.end };
          }
          throw new FormulaSyntaxError(`Unknown name "${tok.text}" — wrap column names in {curly braces}`, tok.start);
        }
        next(); // (
        const args: Node[] = [];
        if (peek().type !== ')') {
          enter();
          args.push(expression());
          while (peek().type === ',') {
            next();
            args.push(expression());
          }
          depth--;
        }
        const close = next();
        if (close.type !== ')') throw new FormulaSyntaxError(`Expected "," or ")" in ${upper}(…)`, close.start);
        return { type: 'call', name: upper, args, start: tok.start, end: close.end };
      }
      case 'eof':
        throw new FormulaSyntaxError('Unexpected end of formula', tok.start);
      default:
        throw new FormulaSyntaxError(`Unexpected "${tok.text}"`, tok.start);
    }
  }

  if (peek().type === 'eof') throw new FormulaSyntaxError('The formula is empty', 0);
  const root = expression();
  const rest = peek();
  if (rest.type !== 'eof') throw new FormulaSyntaxError(`Unexpected "${rest.text}"`, rest.start);
  return root;
}

/** Every reference token in a formula, in source order (for canonicalisation). */
export function referenceTokens(source: string): Token[] {
  return tokenize(source).filter((t) => t.type === 'ref');
}
