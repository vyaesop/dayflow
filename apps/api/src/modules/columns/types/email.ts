import { BadRequestException } from '@nestjs/common';
import { asRecord, asString, EMAIL, isEmpty } from '../helpers';
import { textLike } from './text-like';

export const emailType = textLike({
  id: 'email',
  key: 'email',
  normalizeValue(raw) {
    const value = asRecord(raw, 'email');
    if (isEmpty(value.email)) return null;
    const email = asString(value.email, 'email', 254).trim();
    if (!EMAIL.test(email)) throw new BadRequestException('email must be a valid address');
    return isEmpty(value.label) ? { email } : { email, label: asString(value.label, 'label', 200) };
  },
});
