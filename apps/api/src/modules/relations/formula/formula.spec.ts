import { describe, expect, it } from 'vitest';
import {
  compileFormula,
  displayFormula,
  evaluateFormula,
  findFormulaCycle,
  type FormulaColumn,
  type FormulaValue,
  formulaCellValue,
  makeDate,
  parseIsoDate,
  prepareFormula,
  presentFormulaValue,
  type ResolvedRef,
} from './index';
import { formatNumberPattern } from './functions';
import { parse, tokenize } from './parser';

const COLS: FormulaColumn[] = [
  { id: 'c-num', title: 'Budget', type: 'number' },
  { id: 'c-num2', title: 'Spent', type: 'number' },
  { id: 'c-text', title: 'Notes', type: 'text' },
  { id: 'c-status', title: 'Status', type: 'status' },
  { id: 'c-date', title: 'Due', type: 'date' },
  { id: 'c-date2', title: 'Start date', type: 'date' },
  { id: 'c-tl', title: 'Timeline', type: 'timeline' },
  { id: 'c-check', title: 'Done?', type: 'checkbox' },
  { id: 'c-weird', title: 'Cost {EUR}', type: 'number' },
  { id: 'c-uni', title: 'Équipe 🚀', type: 'text' },
  { id: 'c-f1', title: 'Margin', type: 'formula', settings: { formula: '{c-num} - {c-num2}', resultType: 'number' } },
  { id: 'c-progress', title: 'Progress', type: 'progress' },
];

const CELLS: Record<string, FormulaValue> = {
  'c-num': 100,
  'c-num2': 40,
  'c-text': '  hello   world  ',
  'c-status': 'Working on it',
  'c-date': parseIsoDate('2026-03-31'),
  'c-date2': parseIsoDate('2026-03-27'),
  'c-tl#start': parseIsoDate('2026-01-01'),
  'c-tl#end': parseIsoDate('2026-01-10'),
  'c-tl': '2026-01-01 - 2026-01-10',
  'c-check': true,
  'c-weird': 7,
  'c-uni': 'naïve café 🚀',
  'c-f1': 60,
  'c-progress': 50,
  '@name': 'Launch',
};

const NOW = makeDate(Date.UTC(2026, 10, 1, 9, 30), true);
const TODAY = makeDate(Date.UTC(2026, 10, 1), false);

function run(formula: string, cells: Record<string, FormulaValue> = CELLS): FormulaValue {
  const compiled = compileFormula(formula, COLS, { selfId: 'self' });
  if (!compiled.ok) throw new Error(`compile failed: ${compiled.message}`);
  const prepared = prepareFormula(compiled.canonical, COLS);
  return evaluateFormula(prepared, {
    now: NOW,
    today: TODAY,
    ref: (ref: ResolvedRef) => {
      const key = ref.part ? `${ref.columnId}#${ref.part}` : ref.columnId;
      return key in cells ? cells[key] : null;
    },
  });
}

function display(formula: string, cells?: Record<string, FormulaValue>) {
  return presentFormulaValue(run(formula, cells));
}

function errorCode(formula: string, cells?: Record<string, FormulaValue>): string | null {
  const v = run(formula, cells);
  return typeof v === 'object' && v !== null && v.kind === 'error' ? v.code : null;
}

function compileError(formula: string): string {
  const c = compileFormula(formula, COLS, { selfId: 'self' });
  if (c.ok) throw new Error(`expected "${formula}" to be rejected`);
  return c.message;
}

describe('formula lexer & parser', () => {
  it('tokenizes numbers, strings, refs, idents and operators', () => {
    const types = tokenize('IF({Budget} >= 1.5e2, "a""b", \'c\')').map((t) => t.type);
    expect(types).toEqual(['ident', '(', 'ref', 'op', 'number', ',', 'string', ',', 'string', ')', 'eof']);
  });

  it('decodes doubled and backslash-escaped quotes', () => {
    expect(run('"say ""hi"""')).toBe('say "hi"');
    expect(run('"a\\"b"')).toBe('a"b');
    expect(run("'it''s'")).toBe("it's");
  });

  it('accepts escaped braces in references', () => {
    expect(run('{Cost \\{EUR\\}} * 2')).toBe(14);
  });

  it('normalises != and == operators', () => {
    expect(run('1 != 2')).toBe(true);
    expect(run('2 == 2')).toBe(true);
  });

  it('accepts semicolons as argument separators', () => {
    expect(run('SUM(1; 2; 3)')).toBe(6);
  });

  it('reports syntax errors with a position', () => {
    expect(compileError('1 +')).toMatch(/Unexpected end/);
    expect(compileError('(1 + 2')).toMatch(/Expected "\)"/);
    expect(compileError('"open')).toMatch(/Unterminated text/);
    expect(compileError('{Budget')).toMatch(/Unterminated column reference/);
    expect(compileError('1 $ 2')).toMatch(/Unexpected character "\$" \(at position 3\)/);
    expect(compileError('')).toMatch(/empty/);
    expect(compileError('{ }')).toMatch(/Empty column reference/);
    expect(compileError('1 2')).toMatch(/Unexpected "2"/);
  });

  it('rejects bare identifiers', () => {
    expect(compileError('Budget + 1')).toMatch(/Unknown name "Budget"/);
  });

  it('rejects deeply nested formulas instead of overflowing the stack', () => {
    expect(compileError(`${'('.repeat(200)}1${')'.repeat(200)}`)).toMatch(/nested too deeply/);
  });

  it('rejects formulas over the length limit', () => {
    expect(compileError(`1${' + 1'.repeat(500)}`)).toMatch(/at most 2000/);
  });

  it('parses unary minus below power: -2^2 = -4, 2^-1 = 0.5', () => {
    expect(run('-2^2')).toBe(-4);
    expect(run('2^-1')).toBe(0.5);
    expect(run('2^3^2')).toBe(512);
  });

  it('keeps standard precedence', () => {
    expect(run('1 + 2 * 3')).toBe(7);
    expect(run('(1 + 2) * 3')).toBe(9);
    expect(run('10 - 2 - 3')).toBe(5);
    expect(run('1 + 2 & "x"')).toBe('3x');
    expect(run('1 + 1 = 2')).toBe(true);
    expect(parse('1+2').type).toBe('binary');
  });
});

describe('formula references', () => {
  it('resolves titles case-insensitively and by id', () => {
    expect(run('{budget} + {c-num2}')).toBe(140);
  });

  it('canonicalises references to ids, keeping spacing', () => {
    const c = compileFormula('{Budget}  *  {Spent}', COLS);
    expect(c.ok && c.canonical).toBe('{c-num}  *  {c-num2}');
  });

  it('displays canonical formulas with titles', () => {
    expect(displayFormula('{c-num} + {c-tl#start} & {@name} & {c-weird}', COLS)).toBe(
      '{Budget} + {Timeline#start} & {Name} & {Cost {EUR\\}}',
    );
  });

  it('resolves timeline parts', () => {
    expect(display('{Timeline#end}')).toMatchObject({ type: 'date', value: '2026-01-10' });
    expect(run('DAYS({Timeline#to}, {Timeline#from})')).toBe(9);
    expect(run('{Timeline}')).toBe('2026-01-01 - 2026-01-10');
  });

  it('resolves the item name', () => {
    expect(run('{Name} & "!"')).toBe('Launch!');
    expect(run('UPPER({@name})')).toBe('LAUNCH');
  });

  it('rejects unknown columns and self references', () => {
    expect(compileError('{Nope} + 1')).toMatch(/Unknown column "Nope"/);
    expect(compileFormula('{self}', [...COLS, { id: 'self', title: 'Me', type: 'formula' }], { selfId: 'self' })).toMatchObject({
      ok: false,
      message: expect.stringMatching(/its own column/),
    });
  });

  it('rejects #part on columns that are not dates', () => {
    expect(compileError('{Budget#start}')).toMatch(/only applies to timeline/);
  });

  it('rejects ambiguous titles', () => {
    const cols = [...COLS, { id: 'dup', title: 'budget', type: 'number' }];
    const c = compileFormula('{Budget}', cols);
    expect(c.ok).toBe(false);
  });

  it('reports dependencies', () => {
    const c = compileFormula('{Budget} + {Margin} + {Budget} + LEN({Name})', COLS);
    expect(c.ok && c.dependencies).toEqual(['c-num', 'c-f1']);
  });

  it('turns a reference to a deleted column into #REF!', () => {
    const prepared = prepareFormula('{gone} + 1', COLS);
    const v = evaluateFormula(prepared, { now: NOW, today: TODAY, ref: () => null });
    expect(v).toMatchObject({ kind: 'error', code: '#REF!' });
  });

  it('propagates an error value from a referenced formula', () => {
    expect(errorCode('{Margin} * 2', { ...CELLS, 'c-f1': { kind: 'error', code: '#DIV/0!', message: 'x' } })).toBe('#DIV/0!');
  });

  it('handles unicode titles and values', () => {
    expect(run('LEN({Équipe 🚀})')).toBe(12);
    expect(run('LEFT({Équipe 🚀}, 5)')).toBe('naïve');
    expect(run('RIGHT({Équipe 🚀}, 1)')).toBe('🚀');
    expect(run('UPPER("straße")')).toBe('STRASSE');
  });
});

describe('formula types (save-time checks)', () => {
  it('infers result types', () => {
    const t = (f: string) => {
      const c = compileFormula(f, COLS);
      return c.ok ? c.resultType : c.message;
    };
    expect(t('{Budget} * 2')).toBe('number');
    expect(t('{Notes} & "!"')).toBe('text');
    expect(t('{Budget} > 3')).toBe('boolean');
    expect(t('ADD_DAYS({Due}, 3)')).toBe('date');
    expect(t('{Due} + 1')).toBe('date');
    expect(t('{Due} - {Start date}')).toBe('number');
    expect(t('IF({Done?}, 1, 2)')).toBe('number');
    expect(t('IF({Done?}, 1, "x")')).toBe('any');
    expect(t('SWITCH({Status}, "a", 1, "b", 2, 3)')).toBe('number');
    expect(t('MAX({Due}, {Start date})')).toBe('date');
    expect(t('{Margin} + 1')).toBe('number');
    expect(t('{Progress} / 100')).toBe('number');
  });

  it('rejects type errors', () => {
    expect(compileError('{Due} * 2')).toMatch(/expects a number, not a date/);
    expect(compileError('SQRT("abc")')).toMatch(/expects a number, not the text "abc"/);
    expect(compileError('YEAR(5)')).toMatch(/expects a date, not a number/);
    expect(compileError('YEAR("soon")')).toMatch(/not YYYY-MM-DD/);
    expect(compileError('{Due} + {Start date}')).toMatch(/Two dates cannot be added/);
    expect(compileError('1 - {Due}')).toMatch(/subtracted from a number/);
    expect(compileError('-{Due}')).toMatch(/expects a number/);
  });

  it('accepts numeric text where numbers are expected', () => {
    expect(run('SQRT("16")')).toBe(4);
    expect(run('"2" * "3"')).toBe(6);
  });

  it('rejects unknown functions and wrong arity', () => {
    expect(compileError('FOO(1)')).toMatch(/Unknown function FOO\(\)/);
    expect(compileError('ABS()')).toMatch(/ABS\(\) takes 1 argument, got 0/);
    expect(compileError('IF(1)')).toMatch(/IF\(\) takes 2 to 3 arguments/);
    expect(compileError('SUM()')).toMatch(/at least 1/);
    expect(compileError('TODAY(1)')).toMatch(/takes 0 arguments/);
  });

  it('accepts lowercase function names', () => {
    expect(run('sum(1, 2)')).toBe(3);
  });
});

describe('formula cycles', () => {
  it('finds a cycle across formula columns', () => {
    const graph = new Map([
      ['a', ['b']],
      ['b', ['c', 'x']],
      ['c', ['a']],
    ]);
    expect(findFormulaCycle(graph, 'a')).toEqual(['a', 'b', 'c', 'a']);
  });

  it('returns null for an acyclic graph', () => {
    const graph = new Map([
      ['a', ['b', 'c']],
      ['b', ['c']],
      ['c', []],
    ]);
    expect(findFormulaCycle(graph, 'a')).toBeNull();
  });
});

describe('formula arithmetic', () => {
  it('computes with column values', () => {
    expect(run('{Budget} - {Spent}')).toBe(60);
    expect(run('{Spent} / {Budget} * 100')).toBe(40);
  });

  it('returns #DIV/0! for division by zero', () => {
    expect(errorCode('1 / 0')).toBe('#DIV/0!');
    expect(errorCode('{Budget} / {Spent}', { ...CELLS, 'c-num2': null })).toBe('#DIV/0!');
    expect(errorCode('MOD(5, 0)')).toBe('#DIV/0!');
    expect(errorCode('AVERAGE({Spent})', { ...CELLS, 'c-num2': null })).toBe('#DIV/0!');
    expect(errorCode('POWER(0, -1)')).toBe('#DIV/0!');
  });

  it('treats empty cells as 0 in arithmetic and blank in text', () => {
    const empty = { ...CELLS, 'c-num': null, 'c-text': null };
    expect(run('{Budget} + 5', empty)).toBe(5);
    expect(run('{Notes} & "x"', empty)).toBe('x');
    expect(run('LEN({Notes})', empty)).toBe(0);
  });

  it('avoids float noise in display', () => {
    expect(display('0.1 + 0.2')).toMatchObject({ type: 'number', display: '0.3' });
  });

  it('rejects non-numeric text in arithmetic at run time', () => {
    expect(errorCode('{Notes} * 2')).toBe('#VALUE!');
  });

  it('coerces booleans to numbers', () => {
    expect(run('{Done?} + 1')).toBe(2);
    expect(run('TRUE * 5')).toBe(5);
  });

  it('reports #NUM! for non-real results', () => {
    expect(errorCode('SQRT(-1)')).toBe('#NUM!');
    expect(errorCode('POWER(-8, 0.5)')).toBe('#NUM!');
    expect(errorCode('10 ^ 400')).toBe('#NUM!');
  });

  it('normalises negative zero', () => {
    expect(Object.is(run('-0'), 0)).toBe(true);
    expect(Object.is(run('ROUND(-0.4)'), 0)).toBe(true);
  });
});

describe('formula functions — logic', () => {
  it('IF picks a branch lazily', () => {
    expect(run('IF({Budget} > 50, "big", "small")')).toBe('big');
    expect(run('IF(FALSE, 1 / 0, 2)')).toBe(2);
    expect(run('IF(FALSE, 1)')).toBeNull();
  });

  it('IF propagates an error in the condition', () => {
    expect(errorCode('IF(1/0, 1, 2)')).toBe('#DIV/0!');
  });

  it('AND / OR / NOT', () => {
    expect(run('AND(TRUE, {Done?}, 1)')).toBe(true);
    expect(run('AND(TRUE, 0)')).toBe(false);
    expect(run('OR(FALSE, "")')).toBe(false);
    expect(run('OR(FALSE, "yes")')).toBe(true);
    expect(run('NOT("false")')).toBe(true);
    expect(run('NOT({Notes})', { ...CELLS, 'c-text': null })).toBe(true);
  });

  it('SWITCH matches cases case-insensitively and falls back to the default', () => {
    expect(run('SWITCH({Status}, "done", 1, "working on it", 2, 0)')).toBe(2);
    expect(run('SWITCH({Status}, "done", 1, 0)')).toBe(0);
    expect(errorCode('SWITCH({Status}, "done", 1)')).toBe('#N/A');
    expect(run('SWITCH(2, 1, "one", 2, "two")')).toBe('two');
  });

  it('ISBLANK', () => {
    expect(run('ISBLANK({Notes})', { ...CELLS, 'c-text': null })).toBe(true);
    expect(run('ISBLANK("")')).toBe(true);
    expect(run('ISBLANK(0)')).toBe(false);
    expect(run('ISBLANK({Due})')).toBe(false);
  });

  it('comparisons across types', () => {
    expect(run('"abc" = "ABC"')).toBe(true);
    expect(run('"10" = 10')).toBe(true);
    expect(run('"b" > "a"')).toBe(true);
    expect(run('{Due} > {Start date}')).toBe(true);
    expect(run('{Due} = "2026-03-31"')).toBe(true);
    expect(run('{Notes} = ""', { ...CELLS, 'c-text': null })).toBe(true);
    expect(run('{Budget} = 0', { ...CELLS, 'c-num': null })).toBe(true);
    expect(run('1 <> 1')).toBe(false);
    expect(run('2 <= 2')).toBe(true);
  });
});

describe('formula functions — math', () => {
  it('SUM / AVERAGE skip blanks and non-numeric text', () => {
    expect(run('SUM({Budget}, {Spent}, {Notes}, "5")', { ...CELLS })).toBe(145);
    expect(run('AVERAGE({Budget}, {Spent}, {Notes})', { ...CELLS, 'c-text': null })).toBe(70);
  });

  it('MIN / MAX of numbers and of dates', () => {
    expect(run('MIN(3, 1, 2)')).toBe(1);
    expect(run('MAX(3, 1, 2)')).toBe(3);
    expect(run('MIN({Notes})', { ...CELLS, 'c-text': null })).toBe(0);
    expect(display('MAX({Due}, {Start date})')).toMatchObject({ value: '2026-03-31' });
    expect(display('MIN({Due}, {Start date})')).toMatchObject({ value: '2026-03-27' });
  });

  it('ROUND / ROUNDUP / ROUNDDOWN', () => {
    expect(run('ROUND(1.005, 2)')).toBe(1.01);
    expect(run('ROUND(2.5)')).toBe(3);
    expect(run('ROUND(-2.5)')).toBe(-3);
    expect(run('ROUND(1234.5, -2)')).toBe(1200);
    expect(run('ROUNDUP(1.21, 1)')).toBe(1.3);
    expect(run('ROUNDUP(-1.21, 1)')).toBe(-1.3);
    expect(run('ROUNDDOWN(1.29, 1)')).toBe(1.2);
    expect(run('ROUNDDOWN(-1.29)')).toBe(-1);
  });

  it('ABS / MOD / POWER / SQRT', () => {
    expect(run('ABS(-3.5)')).toBe(3.5);
    expect(run('MOD(10, 3)')).toBe(1);
    expect(run('MOD(-10, 3)')).toBe(2);
    expect(run('MOD(10, -3)')).toBe(-2);
    expect(run('MOD(5.5, 2)')).toBe(1.5);
    expect(run('POWER(2, 10)')).toBe(1024);
    expect(run('SQRT(2) * SQRT(2)')).toBeCloseTo(2, 12);
  });
});

describe('formula functions — text', () => {
  it('CONCATENATE and &', () => {
    expect(run('CONCATENATE({Name}, " - ", {Budget}, " - ", TRUE)')).toBe('Launch - 100 - TRUE');
    expect(run('{Due} & ""')).toBe('2026-03-31');
  });

  it('LEFT / RIGHT / LEN', () => {
    expect(run('LEFT("Dayflow", 3)')).toBe('Day');
    expect(run('LEFT("Dayflow")')).toBe('D');
    expect(run('RIGHT("Dayflow", 4)')).toBe('flow');
    expect(run('RIGHT("Dayflow", 0)')).toBe('');
    expect(run('LEFT("ab", 10)')).toBe('ab');
    expect(errorCode('LEFT("ab", -1)')).toBe('#VALUE!');
    expect(run('LEN(12345)')).toBe(5);
  });

  it('UPPER / LOWER / TRIM', () => {
    expect(run('UPPER("abc")')).toBe('ABC');
    expect(run('LOWER("ÀBC")')).toBe('àbc');
    expect(run('TRIM({Notes})')).toBe('hello world');
  });

  it('REPLACE (1-based) and SUBSTITUTE', () => {
    expect(run('REPLACE("abcdef", 2, 3, "XY")')).toBe('aXYef');
    expect(run('REPLACE("abc", 10, 1, "Z")')).toBe('abcZ');
    expect(errorCode('REPLACE("abc", 0, 1, "Z")')).toBe('#VALUE!');
    expect(run('SUBSTITUTE("a-b-c", "-", "+")')).toBe('a+b+c');
    expect(run('SUBSTITUTE("a-b-c", "-", "+", 2)')).toBe('a-b+c');
    expect(run('SUBSTITUTE("a-b-c", "-", "+", 5)')).toBe('a-b-c');
    expect(run('SUBSTITUTE("abc", "", "x")')).toBe('abc');
  });

  it('caps runaway text', () => {
    const long = 'x'.repeat(1500);
    expect(errorCode(`SUBSTITUTE("${long}", "x", "${'y'.repeat(10)}")`)).toBe('#VALUE!');
  });

  it('TEXT formats numbers', () => {
    expect(run('TEXT(1234.5, "#,##0.00")')).toBe('1,234.50');
    expect(run('TEXT(0.256, "0%")')).toBe('26%');
    expect(run('TEXT(3.14159, "0.00")')).toBe('3.14');
    expect(run('TEXT(5, "$0")')).toBe('$5');
    expect(run('TEXT(-1234.567, "#,##0.0 EUR")')).toBe('-1,234.6 EUR');
    expect(run('TEXT(42)')).toBe('42');
    expect(run('TEXT("abc", "0.00")')).toBe('abc');
  });

  it('TEXT formats dates', () => {
    expect(run('TEXT({Due}, "DD/MM/YYYY")')).toBe('31/03/2026');
  });

  it('formatNumberPattern edge cases', () => {
    expect(formatNumberPattern(0.5, '#.##')).toBe('.5');
    expect(formatNumberPattern(1000000, '#,##0')).toBe('1,000,000');
    expect(formatNumberPattern(7, '000')).toBe('007');
    expect(formatNumberPattern(-0.0001, '0.00')).toBe('0.00');
  });
});

describe('formula functions — dates', () => {
  it('TODAY and NOW come from the context', () => {
    expect(display('TODAY()')).toMatchObject({ type: 'date', value: '2026-11-01' });
    expect(display('NOW()')).toMatchObject({ type: 'date', value: '2026-11-01 09:30' });
  });

  it('DAYS between dates', () => {
    expect(run('DAYS({Due}, {Start date})')).toBe(4);
    expect(run('DAYS({Start date}, {Due})')).toBe(-4);
    expect(run('DAYS({Due}, {Notes})', { ...CELLS, 'c-text': null })).toBeNull();
    expect(run('DAYS("2026-03-01", "2026-02-01")')).toBe(28);
    expect(run('DAYS("2024-03-01", "2024-02-01")')).toBe(29);
  });

  it('counts whole days across daylight-saving changes', () => {
    // EU clocks go forward on 2026-03-29, US on 2026-03-08, back on 2026-10-25 / 11-01.
    expect(run('DAYS("2026-03-30", "2026-03-28")')).toBe(2);
    expect(run('DAYS("2026-03-09", "2026-03-07")')).toBe(2);
    expect(run('DAYS("2026-10-26", "2026-10-24")')).toBe(2);
    expect(display('ADD_DAYS("2026-03-28", 1)')).toMatchObject({ value: '2026-03-29' });
    expect(display('"2026-10-24" + 2')).toMatchObject({ value: '2026-10-26' });
    expect(run('"2026-11-02" - "2026-10-31"')).toBe(0 + 2);
  });

  it('subtracts dates with a time as fractional days', () => {
    expect(run('DAYS(DATEVALUE("2026-01-02 12:00"), DATEVALUE("2026-01-01 00:00"))')).toBe(1.5);
  });

  it('WORKDAYS counts Monday–Friday inclusively', () => {
    // 2026-03-27 is a Friday, 2026-03-31 a Tuesday.
    expect(run('WORKDAYS({Due}, {Start date})')).toBe(3);
    expect(run('WORKDAYS({Start date}, {Due})')).toBe(-3);
    expect(run('WORKDAYS("2026-03-28", "2026-03-29")')).toBe(0);
    expect(run('WORKDAYS("2026-03-30", "2026-03-30")')).toBe(1);
    expect(run('WORKDAYS("2026-04-24", "2026-03-30")')).toBe(20);
  });

  it('ADD_DAYS / YEAR / MONTH / DAY', () => {
    expect(display('ADD_DAYS({Due}, 1)')).toMatchObject({ value: '2026-04-01' });
    expect(display('ADD_DAYS({Due}, -31)')).toMatchObject({ value: '2026-02-28' });
    expect(run('ADD_DAYS({Notes}, 1)', { ...CELLS, 'c-text': null })).toBeNull();
    expect(run('YEAR({Due})')).toBe(2026);
    expect(run('MONTH({Due})')).toBe(3);
    expect(run('DAY({Due})')).toBe(31);
    expect(display('{Due} - 1')).toMatchObject({ value: '2026-03-30' });
  });

  it('ETDATE / ETYEAR / ETMONTH / ETDAY / EFY read dates in the Ethiopian calendar', () => {
    // {Due} = 2026-03-31 = Megabit 22, 2018 EC.
    expect(run('ETDATE({Due})')).toBe('Megabit 22, 2018');
    expect(run('ETDATE({Due}, "geez")')).toBe('መጋቢት 22, 2018');
    expect(run('ETDATE("2024-09-11")')).toBe('Meskerem 1, 2017');
    expect(run('ETDATE("2023-09-11")')).toBe('Pagume 6, 2015');
    expect(run('ETYEAR({Due})')).toBe(2018);
    expect(run('ETMONTH("2024-09-10")')).toBe(13);
    expect(run('ETDAY({Due})')).toBe(22);
    expect(run('EFY("2024-07-07")')).toBe(2016);
    expect(run('EFY("2024-07-08")')).toBe(2017);
    expect(run('EFY({Due})')).toBe(2018);
    expect(run('ETYEAR({Notes})', { ...CELLS, 'c-text': null })).toBeNull();
    expect(errorCode('ETDATE({Due}, "klingon")')).toBe('#VALUE!');
    expect(compileError('ETYEAR(5)')).toMatch(/expects a date, not a number/);
  });

  it('WEEKNUM follows ISO-8601', () => {
    expect(run('WEEKNUM("2026-01-01")')).toBe(1);
    expect(run('WEEKNUM("2027-01-01")')).toBe(53);
    expect(run('WEEKNUM("2024-12-30")')).toBe(1);
    expect(run('WEEKNUM("2026-03-31")')).toBe(14);
  });

  it('DATEVALUE parses ISO dates and rejects others', () => {
    expect(display('DATEVALUE("2026-02-28")')).toMatchObject({ type: 'date', value: '2026-02-28' });
    expect(errorCode('DATEVALUE("2026-02-30")')).toBe('#VALUE!');
    expect(errorCode('DATEVALUE("next week")')).toBe('#VALUE!');
    expect(run('DATEVALUE("")')).toBeNull();
  });

  it('FORMAT_DATE with default and custom patterns', () => {
    expect(run('FORMAT_DATE({Due})')).toBe('Mar 31, 2026');
    expect(run('FORMAT_DATE({Due}, "dddd D MMMM YY")')).toBe('Tuesday 31 March 26');
    expect(run('FORMAT_DATE(NOW(), "h:mm A [on] ddd")')).toBe('9:30 AM on Sun');
    expect(run('FORMAT_DATE({Notes})', { ...CELLS, 'c-text': null })).toBe('');
  });

  it('runtime date errors are #VALUE!', () => {
    expect(errorCode('YEAR({Notes})')).toBe('#VALUE!');
  });
});

describe('formula presentation', () => {
  it('presents each result type', () => {
    expect(presentFormulaValue(3)).toEqual({ type: 'number', value: 3, display: '3' });
    expect(presentFormulaValue('x')).toEqual({ type: 'text', value: 'x', display: 'x' });
    expect(presentFormulaValue(true)).toEqual({ type: 'boolean', value: true, display: 'TRUE' });
    expect(presentFormulaValue(null)).toBeNull();
    expect(presentFormulaValue('')).toBeNull();
    expect(presentFormulaValue({ kind: 'error', code: '#REF!', message: 'gone' })).toEqual({
      type: 'error',
      error: { code: '#REF!', message: 'gone' },
      display: '#REF!',
    });
  });

  it('round-trips cells for formulas that reference formulas', () => {
    for (const v of [5, 'x', false, parseIsoDate('2026-01-02')!, { kind: 'error' as const, code: '#N/A' as const, message: 'm' }]) {
      expect(formulaCellValue(presentFormulaValue(v))).toEqual(v);
    }
  });

  it('never throws on a corrupt stored formula', () => {
    const prepared = prepareFormula('SUM(', COLS);
    expect(evaluateFormula(prepared, { now: NOW, today: TODAY, ref: () => null })).toMatchObject({ kind: 'error', code: '#NAME?' });
  });
});

describe('formula table', () => {
  it.each<[string, FormulaValue]>([
    ['1 + 2 * 3 - 4 / 2', 5],
    ['(2 + 3) ^ 2', 25],
    ['ROUND({Budget} / 3, 2)', 33.33],
    ['IF({Budget} > {Spent}, "under", "over")', 'under'],
    ['IF(AND({Done?}, {Budget} >= 100), "ok", "no")', 'ok'],
    ['OR({Budget} < 0, {Spent} < 0)', false],
    ['SWITCH(MONTH({Due}), 1, "Q1", 2, "Q1", 3, "Q1", "later")', 'Q1'],
    ['CONCATENATE(LEFT({Name}, 3), "-", RIGHT("2026", 2))', 'Lau-26'],
    ['UPPER(TRIM("  a  b "))', 'A B'],
    ['LEN(SUBSTITUTE("banana", "a", ""))', 3],
    ['MOD(DAYS({Due}, {Start date}), 3)', 1],
    ['TEXT({Budget} * 1.5, "0.0")', '150.0'],
    ['TEXT({Spent} / {Budget}, "0%")', '40%'],
    ['ABS({Spent} - {Budget})', 60],
    ['MAX({Budget}, {Spent}, 250)', 250],
    ['MIN({Budget}, {Spent}, -1)', -1],
    ['SUM({Budget}, {Spent}, {Margin})', 200],
    ['AVERAGE(1, 2, 3, 4)', 2.5],
    ['YEAR(TODAY()) - 2000', 26],
    ['WEEKNUM(TODAY())', 44],
    ['DAYS(TODAY(), {Due})', 215],
    ['ISBLANK({Notes}) = FALSE', true],
    ['{Progress} / 100', 0.5],
    ['"a" & 1 & TRUE', 'a1TRUE'],
    ['NOT(1 = 2)', true],
    ['IF({Status} = "Working on it", 1, 0)', 1],
    ['LEFT("🚀🚀🚀", 2)', '🚀🚀'],
    ['LEN("e\u0301")', 2],
    ['ROUNDUP(0.0001, 3)', 0.001],
    ['ROUNDDOWN(-0.0001, 3)', 0],
  ])('%s', (formula, expected) => {
    expect(run(formula)).toEqual(expected);
  });
});
