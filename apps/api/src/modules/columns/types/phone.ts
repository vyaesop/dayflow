import { BadRequestException } from '@nestjs/common';
import { asRecord, asString, COUNTRY_CODE, isEmpty, PHONE } from '../helpers';
import { textLike } from './text-like';

export const phoneType = textLike({
  id: 'phone',
  key: 'phone',
  normalizeValue(raw) {
    const value = asRecord(raw, 'phone');
    if (isEmpty(value.phone)) return null;
    const phone = asString(value.phone, 'phone', 32).trim();
    if (!PHONE.test(phone)) throw new BadRequestException('phone may only contain digits, spaces, +, -, ( and )');
    if (isEmpty(value.countryCode)) return { phone };
    const countryCode = asString(value.countryCode, 'countryCode', 2).toUpperCase();
    if (!COUNTRY_CODE.test(countryCode)) throw new BadRequestException('countryCode must be an ISO-2 code');
    return { phone, countryCode };
  },
});
