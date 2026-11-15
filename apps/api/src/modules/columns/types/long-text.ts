import { asRecord, asString, isEmpty } from '../helpers';
import { textLike } from './text-like';

export const longTextType = textLike({
  id: 'long_text',
  key: 'text',
  searchKey: 'text',
  normalizeValue(raw) {
    const value = asRecord(raw, 'long_text');
    if (isEmpty(value.text)) return null;
    const text = asString(value.text, 'text', 20_000);
    return text.trim().length ? { text } : null;
  },
});
