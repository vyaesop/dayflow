import { describe, expect, it } from 'vitest';
import { fold, HL_START, HL_STOP, highlightWords, parseHeadline, parseSearchQuery, prefixLexeme, toHighlight } from './search-text';

describe('parseSearchQuery', () => {
  it('splits off the word being typed as a prefix', () => {
    expect(parseSearchQuery('launch pl')).toEqual({ websearch: 'launch', prefix: 'pl' });
    expect(parseSearchQuery('  espr ')).toEqual({ websearch: '', prefix: 'espr' });
  });

  it('leaves phrases, exclusions and operators to websearch', () => {
    expect(parseSearchQuery('"launch plan"')).toEqual({ websearch: '"launch plan"', prefix: null });
    expect(parseSearchQuery('"launch pl')).toEqual({ websearch: '"launch pl', prefix: null });
    expect(parseSearchQuery('launch -draft')).toEqual({ websearch: 'launch -draft', prefix: null });
    expect(parseSearchQuery('launch or')).toEqual({ websearch: 'launch or', prefix: null });
  });

  it('strips tsquery syntax from the prefix', () => {
    expect(parseSearchQuery("o'neil")).toEqual({ websearch: '', prefix: 'oneil' });
    expect(parseSearchQuery('a & b|c:*')).toEqual({ websearch: 'a &', prefix: 'bc' });
    expect(parseSearchQuery('x :*!')).toEqual({ websearch: 'x :*!', prefix: null });
    expect(prefixLexeme('bc')).toBe("'bc':*");
  });

  it('is empty for blank input', () => {
    expect(parseSearchQuery('   ')).toEqual({ websearch: '', prefix: null });
  });
});

describe('highlights', () => {
  it('turns ts_headline marks into ranges', () => {
    const marked = `the ${HL_START}quick${HL_STOP} brown ${HL_START}fox${HL_STOP}`;
    expect(parseHeadline(marked)).toEqual({ text: 'the quick brown fox', ranges: [[4, 9], [16, 19]] });
  });

  it('falls back to accent-insensitive word matching', () => {
    expect(highlightWords('Zoë Searcher', 'zoe')).toEqual({ text: 'Zoë Searcher', ranges: [[0, 3]] });
    expect(highlightWords('Plan plan PLAN', 'plan')).toEqual({ text: 'Plan plan PLAN', ranges: [[0, 4], [5, 9], [10, 14]] });
    expect(highlightWords('abc', 'a')).toEqual({ text: 'abc', ranges: [] });
    expect(toHighlight('no marks', 'no marks', 'marks')).toEqual({ text: 'no marks', ranges: [[3, 8]] });
  });

  it('folds without changing offsets', () => {
    expect(fold('Café ÉCOLE')).toBe('cafe ecole');
    expect(fold('Café').length).toBe(4);
  });
});
