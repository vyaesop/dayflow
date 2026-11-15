import { BadRequestException } from '@nestjs/common';
import { asRecord, asString, isEmpty } from '../helpers';
import { textLike } from './text-like';

/** Filters, sorts and exports on the url. */
export const linkType = textLike({
  id: 'link',
  key: 'url',
  normalizeValue(raw) {
    const value = asRecord(raw, 'link');
    if (isEmpty(value.url)) return null;
    const url = asString(value.url, 'url', 2048);
    let parsed: URL;
    try {
      parsed = new URL(url);
    } catch {
      throw new BadRequestException('url must be an absolute URL');
    }
    if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
      throw new BadRequestException('url must use http or https');
    }
    return isEmpty(value.label) ? { url } : { url, label: asString(value.label, 'label', 200) };
  },
});
