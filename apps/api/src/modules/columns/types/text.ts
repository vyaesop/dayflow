import { asRecord, asString, isEmpty } from '../helpers';
import { textLike } from './text-like';

export const textType = textLike({
  id: 'text',
  key: 'text',
  searchKey: 'text',
  normalizeValue(raw) {
    const value = asRecord(raw, 'text');
    if (isEmpty(value.text)) return null;
    const text = asString(value.text, 'text', 5000);
    return text.length ? { text } : null;
  },
});
