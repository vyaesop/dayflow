/**
 * The formula engine: compile (parse + resolve + type-check) at column save,
 * evaluate per item at read time. Pure — no I/O, no `eval`.
 *
 * Column references are stored canonically as `{<columnId>}` (or
 * `{<columnId>#start}` / `{<columnId>#end}` for a timeline's ends, and
 * `{@name}` for the item name) so renaming a column never breaks a formula.
 * Editors substitute the titles back for display.
 */
import { compareValues, FUNCTIONS, power, type CallContext } from './functions';
import { FormulaSyntaxError, parse, referenceTokens, type Node } from './parser';
import {
  abort,
  checkNumber,
  checkText,
  DAY_MS,
  epochDay,
  FormulaAbort,
  type FormulaDate,
  type FormulaError,
  type FormulaValue,
  formatIsoDate,
  formatNumber,
  isDate,
  isError,
  makeDate,
  parseIsoDate,
  type StaticType,
  toNumber,
  toText,
  err,
} from './values';

export { FormulaSyntaxError, parse } from './parser';
export { FUNCTIONS } from './functions';
export * from './values';

export const NAME_REF = '@name';

export interface FormulaColumn {
  id: string;
  title: string;
  type: string;
  settings?: unknown;
}

export type RefPart = 'start' | 'end';

export interface ResolvedRef {
  /** A column id, or `@name` for the item name. */
  columnId: string;
  part?: RefPart;
}

export interface CompiledFormula {
  ok: true;
  /** The formula with every reference rewritten to its canonical id form. */
  canonical: string;
  resultType: StaticType;
  /** Column ids this formula reads (excluding the item name). */
  dependencies: string[];
}

export interface FormulaCompileError {
  ok: false;
  message: string;
  position?: number;
}

class CompileFailure extends Error {
  constructor(
    message: string,
    readonly position?: number,
  ) {
    super(message);
  }
}

const PART_SUFFIX = /^(.*)#(start|end|from|to)$/i;
const NAME_ALIASES = new Set(['name', 'item name', 'item']);

/** Resolves one reference name against the columns; throws CompileFailure. */
function resolveName(name: string, columns: FormulaColumn[], position: number): ResolvedRef {
  if (name.toLowerCase() === NAME_REF) return { columnId: NAME_REF };

  const byIdOrTitle = (key: string): FormulaColumn | null => {
    const exact = columns.find((c) => c.id === key);
    if (exact) return exact;
    const lower = key.trim().toLowerCase();
    const titled = columns.filter((c) => c.title.trim().toLowerCase() === lower);
    if (titled.length > 1) {
      throw new CompileFailure(`Several columns are titled "${key}" — rename one of them`, position);
    }
    return titled[0] ?? null;
  };

  const whole = byIdOrTitle(name);
  if (whole) return { columnId: whole.id };

  const m = PART_SUFFIX.exec(name);
  if (m) {
    const base = byIdOrTitle(m[1]);
    if (base) {
      if (base.type !== 'timeline' && base.type !== 'date') {
        throw new CompileFailure(`"#${m[2]}" only applies to timeline and date columns`, position);
      }
      const part = m[2].toLowerCase();
      return { columnId: base.id, part: part === 'start' || part === 'from' ? 'start' : 'end' };
    }
  }
  if (NAME_ALIASES.has(name.trim().toLowerCase())) return { columnId: NAME_REF };
  throw new CompileFailure(`Unknown column "${name}"`, position);
}

/** The formula type a column reference produces. */
export function refType(column: FormulaColumn | undefined, part?: RefPart): StaticType {
  if (!column) return 'text';
  const settings = (column.settings ?? {}) as Record<string, unknown>;
  switch (column.type) {
    case 'number':
    case 'rating':
    case 'vote':
    case 'files':
    case 'item_id':
    case 'auto_number':
    case 'progress':
    case 'time_tracking':
      return 'number';
    case 'checkbox':
      return 'boolean';
    case 'date':
    case 'creation_log':
    case 'last_updated':
      return 'date';
    case 'timeline':
      return part ? 'date' : 'text';
    case 'formula': {
      const t = settings.resultType;
      return t === 'number' || t === 'text' || t === 'boolean' || t === 'date' ? t : 'any';
    }
    case 'mirror': {
      const k = settings.resultKind;
      return k === 'number' ? 'number' : k === 'date' ? 'date' : 'text';
    }
    default:
      return 'text';
  }
}

function isNumericLiteral(node: Node): boolean {
  return node.type === 'string' && node.value.trim() !== '' && Number.isFinite(Number(node.value));
}

/** Static type inference with the checks that reject a formula at save time. */
function check(node: Node, refs: Map<Node, ResolvedRef>, columns: Map<string, FormulaColumn>): StaticType {
  const expect = (child: Node, type: StaticType, expected: StaticType, what: string) => {
    if (expected === 'number') {
      if (type === 'date') throw new CompileFailure(`${what} expects a number, not a date`, child.start);
      if (child.type === 'string' && !isNumericLiteral(child)) {
        throw new CompileFailure(`${what} expects a number, not the text "${child.value}"`, child.start);
      }
    } else if (expected === 'date') {
      if (type === 'number' || type === 'boolean') {
        throw new CompileFailure(`${what} expects a date, not a ${type}`, child.start);
      }
      if (child.type === 'string' && !parseIsoDate(child.value)) {
        throw new CompileFailure(`${what} expects a date; "${child.value}" is not YYYY-MM-DD`, child.start);
      }
    }
  };

  switch (node.type) {
    case 'number':
      return 'number';
    case 'string':
      // A literal ISO date is a date, as in spreadsheets: "2026-01-31" + 1.
      return parseIsoDate(node.value) ? 'date' : 'text';
    case 'boolean':
      return 'boolean';
    case 'ref': {
      const ref = refs.get(node)!;
      if (ref.columnId === NAME_REF) return 'text';
      return refType(columns.get(ref.columnId), ref.part);
    }
    case 'unary': {
      const t = check(node.operand, refs, columns);
      expect(node.operand, t, 'number', `"${node.op}"`);
      return 'number';
    }
    case 'binary': {
      const l = check(node.left, refs, columns);
      const r = check(node.right, refs, columns);
      switch (node.op) {
        case '&':
          return 'text';
        case '=':
        case '<>':
        case '<':
        case '<=':
        case '>':
        case '>=':
          return 'boolean';
        case '+':
          if (l === 'date' && r === 'date') throw new CompileFailure('Two dates cannot be added', node.start);
          if (l === 'date') return expect(node.right, r, 'number', '"+"'), 'date';
          if (r === 'date') return expect(node.left, l, 'number', '"+"'), 'date';
          expect(node.left, l, 'number', '"+"');
          expect(node.right, r, 'number', '"+"');
          return l === 'any' || r === 'any' ? 'any' : 'number';
        case '-':
          if (l === 'date' && r === 'date') return 'number';
          if (l === 'date') return expect(node.right, r, 'number', '"-"'), 'date';
          if (r === 'date') throw new CompileFailure('A date cannot be subtracted from a number', node.start);
          expect(node.left, l, 'number', '"-"');
          expect(node.right, r, 'number', '"-"');
          return l === 'any' || r === 'any' ? 'any' : 'number';
        default:
          expect(node.left, l, 'number', `"${node.op}"`);
          expect(node.right, r, 'number', `"${node.op}"`);
          return 'number';
      }
    }
    case 'call': {
      const spec = FUNCTIONS[node.name];
      if (!spec) throw new CompileFailure(`Unknown function ${node.name}()`, node.start);
      const n = node.args.length;
      if (n < spec.minArgs || n > spec.maxArgs) {
        const range =
          spec.minArgs === spec.maxArgs
            ? `${spec.minArgs}`
            : spec.maxArgs === Infinity
              ? `at least ${spec.minArgs}`
              : `${spec.minArgs} to ${spec.maxArgs}`;
        throw new CompileFailure(`${node.name}() takes ${range} argument${range === '1' ? '' : 's'}, got ${n}`, node.start);
      }
      const types = node.args.map((arg, i) => {
        const t = check(arg, refs, columns);
        const expected = spec.params[Math.min(i, spec.params.length - 1)] ?? 'any';
        expect(arg, t, expected, `${node.name}() argument ${i + 1}`);
        return t;
      });
      return typeof spec.returns === 'function' ? spec.returns(types) : spec.returns;
    }
  }
}

function collectRefs(node: Node, out: Node[]): Node[] {
  switch (node.type) {
    case 'ref':
      out.push(node);
      break;
    case 'unary':
      collectRefs(node.operand, out);
      break;
    case 'binary':
      collectRefs(node.left, out);
      collectRefs(node.right, out);
      break;
    case 'call':
      for (const a of node.args) collectRefs(a, out);
      break;
  }
  return out;
}

function canonicalRef(ref: ResolvedRef): string {
  return `{${ref.columnId}${ref.part ? `#${ref.part}` : ''}}`;
}

/**
 * Compiles a formula for column `selfId` among `columns`: syntax, references,
 * functions and arity, and the type checks above. Cycles across formula
 * columns are checked separately (`findFormulaCycle`) because they need every
 * formula on the board.
 */
export function compileFormula(
  source: string,
  columns: FormulaColumn[],
  options: { selfId?: string } = {},
): CompiledFormula | FormulaCompileError {
  try {
    const ast = parse(source);
    const refNodes = collectRefs(ast, []);
    const refs = new Map<Node, ResolvedRef>();
    for (const node of refNodes) {
      if (node.type !== 'ref') continue;
      const resolved = resolveName(node.name, columns, node.start);
      if (options.selfId && resolved.columnId === options.selfId) {
        throw new CompileFailure('A formula cannot reference its own column', node.start);
      }
      refs.set(node, resolved);
    }
    const byId = new Map(columns.map((c) => [c.id, c] as const));
    const resultType = check(ast, refs, byId);

    // Rewrite reference tokens in place, keeping the author's spacing.
    const tokens = referenceTokens(source);
    let canonical = '';
    let cursor = 0;
    for (const token of tokens) {
      const resolved = resolveName(token.value as string, columns, token.start);
      canonical += source.slice(cursor, token.start) + canonicalRef(resolved);
      cursor = token.end;
    }
    canonical += source.slice(cursor);

    const dependencies = [...new Set([...refs.values()].map((r) => r.columnId).filter((id) => id !== NAME_REF))];
    return { ok: true, canonical, resultType, dependencies };
  } catch (e) {
    if (e instanceof FormulaSyntaxError) return { ok: false, message: e.message, position: e.position };
    if (e instanceof CompileFailure) {
      return { ok: false, message: e.position === undefined ? e.message : `${e.message} (at position ${e.position + 1})`, position: e.position };
    }
    throw e;
  }
}

/** Replaces canonical `{<id>}` references with `{Title}` for display. */
export function displayFormula(canonical: string, columns: FormulaColumn[]): string {
  try {
    const tokens = referenceTokens(canonical);
    let out = '';
    let cursor = 0;
    for (const token of tokens) {
      const name = token.value as string;
      const m = PART_SUFFIX.exec(name);
      const id = m ? m[1] : name;
      const column = columns.find((c) => c.id === id);
      const title = id === NAME_REF ? 'Name' : column ? column.title.replace(/[\\}]/g, (c) => `\\${c}`) : name;
      out += canonical.slice(cursor, token.start) + `{${title}${m ? `#${m[2]}` : ''}}`;
      cursor = token.end;
    }
    return out + canonical.slice(cursor);
  } catch {
    return canonical;
  }
}

/** Rewrites canonical `{<id>}` references through `idMap` (board duplication). */
export function remapFormulaRefs(canonical: string, idMap: Map<string, string>): string {
  try {
    const tokens = referenceTokens(canonical);
    let out = '';
    let cursor = 0;
    for (const token of tokens) {
      const name = token.value as string;
      const m = PART_SUFFIX.exec(name);
      const id = m ? m[1] : name;
      const mapped = idMap.get(id);
      out += canonical.slice(cursor, token.start) + (mapped ? `{${mapped}${m ? `#${m[2]}` : ''}}` : token.text);
      cursor = token.end;
    }
    return out + canonical.slice(cursor);
  } catch {
    return canonical;
  }
}

/**
 * The first cycle through formula columns reachable from `start`, as a list of
 * column ids, or null. `graph` maps each formula column to the columns it
 * references.
 */
export function findFormulaCycle(graph: Map<string, string[]>, start: string): string[] | null {
  const path: string[] = [];
  const onPath = new Set<string>();
  const done = new Set<string>();
  const visit = (id: string): string[] | null => {
    if (onPath.has(id)) return [...path.slice(path.indexOf(id)), id];
    if (done.has(id) || !graph.has(id)) return null;
    onPath.add(id);
    path.push(id);
    for (const dep of graph.get(id) ?? []) {
      const cycle = visit(dep);
      if (cycle) return cycle;
    }
    path.pop();
    onPath.delete(id);
    done.add(id);
    return null;
  };
  return visit(start);
}

// ---------------------------------------------------------------- evaluation

/** A canonical formula parsed once per board load, with its references resolved leniently. */
export interface PreparedFormula {
  ast: Node | null;
  /** Set when the stored formula no longer parses; every cell shows it. */
  error: FormulaError | null;
  refs: Map<Node, ResolvedRef | FormulaError>;
}

export function prepareFormula(canonical: string, columns: FormulaColumn[]): PreparedFormula {
  let ast: Node;
  try {
    ast = parse(canonical);
  } catch (e) {
    return { ast: null, error: err('#NAME?', e instanceof Error ? e.message : 'Invalid formula'), refs: new Map() };
  }
  const refs = new Map<Node, ResolvedRef | FormulaError>();
  for (const node of collectRefs(ast, [])) {
    if (node.type !== 'ref') continue;
    try {
      refs.set(node, resolveName(node.name, columns, node.start));
    } catch {
      refs.set(node, err('#REF!', `Column "${node.name}" no longer exists`));
    }
  }
  return { ast, error: null, refs };
}

export interface EvalEnv {
  now: FormulaDate;
  today: FormulaDate;
  /** The value of a reference for the current item. */
  ref: (ref: ResolvedRef) => FormulaValue;
}

/** Evaluates a prepared formula; never throws — failures are error values. */
export function evaluateFormula(prepared: PreparedFormula, env: EvalEnv): FormulaValue {
  if (prepared.error || !prepared.ast) return prepared.error ?? err('#NAME?', 'Invalid formula');
  const ctx: CallContext = { now: env.now, today: env.today };

  const ev = (node: Node): FormulaValue => {
    switch (node.type) {
      case 'number':
        return node.value;
      case 'string':
        return node.value;
      case 'boolean':
        return node.value;
      case 'ref': {
        const ref = prepared.refs.get(node);
        if (!ref) return err('#REF!', 'Unresolved reference');
        if ('kind' in ref) return ref;
        return env.ref(ref);
      }
      case 'unary': {
        const v = ev(node.operand);
        if (isError(v)) return v;
        const n = toNumber(v, `"${node.op}"`);
        return node.op === '-' ? (n === 0 ? 0 : -n) : n;
      }
      case 'binary':
        return binary(node.op, ev(node.left), ev(node.right));
      case 'call': {
        const spec = FUNCTIONS[node.name];
        if (!spec) return err('#NAME?', `Unknown function ${node.name}()`);
        if (spec.lazy && spec.lazyImpl) {
          const thunks = node.args.map((a) => () => {
            const v = ev(a);
            if (isError(v)) abort(v.code, v.message);
            return v;
          });
          return spec.lazyImpl(thunks, ctx);
        }
        const args = node.args.map(ev);
        const failed = args.find(isError);
        if (failed) return failed;
        return spec.impl(args, ctx);
      }
    }
  };

  try {
    const result = ev(prepared.ast);
    if (typeof result === 'number') return checkNumber(result);
    if (typeof result === 'string') return checkText(result);
    return result;
  } catch (e) {
    if (e instanceof FormulaAbort) return e.value;
    if (e instanceof RangeError) return err('#VALUE!', 'The formula is too complex to evaluate');
    throw e;
  }
}

/** Date-like text counts as a date in date arithmetic. */
function dateish(v: FormulaValue): FormulaValue {
  return typeof v === 'string' ? (parseIsoDate(v) ?? v) : v;
}

function binary(op: string, x: FormulaValue, y: FormulaValue): FormulaValue {
  if (isError(x)) return x;
  if (isError(y)) return y;
  const arithmetic = op === '+' || op === '-';
  const a = arithmetic ? dateish(x) : x;
  const b = arithmetic ? dateish(y) : y;
  switch (op) {
    case '+': {
      if (isDate(a) && isDate(b)) abort('#VALUE!', 'Two dates cannot be added');
      if (isDate(a)) return shiftDate(a, toNumber(b, '"+"'));
      if (isDate(b)) return shiftDate(b, toNumber(a, '"+"'));
      return checkNumber(toNumber(a, '"+"') + toNumber(b, '"+"'));
    }
    case '-': {
      if (isDate(a) && isDate(b)) {
        if (!a.hasTime && !b.hasTime) return epochDay(a) - epochDay(b);
        return Number(((a.ms - b.ms) / DAY_MS).toPrecision(12));
      }
      if (isDate(a)) return shiftDate(a, -toNumber(b, '"-"'));
      if (isDate(b)) abort('#VALUE!', 'A date cannot be subtracted from a number');
      return checkNumber(toNumber(a, '"-"') - toNumber(b, '"-"'));
    }
    case '*':
      return checkNumber(toNumber(a, '"*"') * toNumber(b, '"*"'));
    case '/': {
      const d = toNumber(b, '"/"');
      if (d === 0) abort('#DIV/0!', 'Division by zero');
      return checkNumber(toNumber(a, '"/"') / d);
    }
    case '^':
      return power(toNumber(a, '"^"'), toNumber(b, '"^"'));
    case '&':
      return checkText(toText(a) + toText(b));
    case '=':
      return compareValues(a, b) === 0;
    case '<>':
      return compareValues(a, b) !== 0;
    case '<':
      return compareValues(a, b) < 0;
    case '<=':
      return compareValues(a, b) <= 0;
    case '>':
      return compareValues(a, b) > 0;
    case '>=':
      return compareValues(a, b) >= 0;
    default:
      return err('#VALUE!', `Unknown operator ${op}`);
  }
}

function shiftDate(d: FormulaDate, days: number): FormulaDate {
  return makeDate(d.ms + (d.hasTime ? days : Math.trunc(days)) * DAY_MS, d.hasTime);
}

// ---------------------------------------------------------------- presentation

/** A formula cell as it appears in board payloads. Blank results are `null`. */
export type FormulaCell =
  | { type: 'number'; value: number; display: string }
  | { type: 'text'; value: string; display: string }
  | { type: 'boolean'; value: boolean; display: string }
  | { type: 'date'; value: string; display: string }
  | { type: 'error'; error: { code: string; message: string }; display: string };

export function presentFormulaValue(v: FormulaValue): FormulaCell | null {
  if (v === null || v === '') return null;
  if (typeof v === 'number') return { type: 'number', value: v, display: formatNumber(v) };
  if (typeof v === 'string') return { type: 'text', value: v, display: v };
  if (typeof v === 'boolean') return { type: 'boolean', value: v, display: v ? 'TRUE' : 'FALSE' };
  if (isDate(v)) {
    const iso = formatIsoDate(v);
    return { type: 'date', value: iso, display: iso };
  }
  return { type: 'error', error: { code: v.code, message: v.message }, display: v.code };
}

/** Reads a formula cell back into a runtime value (formulas referencing formulas). */
export function formulaCellValue(cell: FormulaCell | null): FormulaValue {
  if (!cell) return null;
  switch (cell.type) {
    case 'number':
    case 'text':
    case 'boolean':
      return cell.value;
    case 'date':
      return parseIsoDate(cell.value);
    case 'error':
      return err(cell.error.code as FormulaError['code'], cell.error.message);
  }
}
