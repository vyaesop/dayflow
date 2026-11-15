import { BadRequestException } from '@nestjs/common';
import { asRecord, asString, isEmpty } from '../helpers';
import { textLike } from './text-like';

/** Filters, sorts and exports on the address. */
export const locationType = textLike({
  id: 'location',
  key: 'address',
  normalizeValue(raw) {
    const value = asRecord(raw, 'location');
    if (isEmpty(value.address)) return null;
    const address = asString(value.address, 'address', 500);
    const out: Record<string, unknown> = { address };
    if (!isEmpty(value.lat) && !isEmpty(value.lng)) {
      const lat = value.lat;
      const lng = value.lng;
      if (typeof lat !== 'number' || typeof lng !== 'number') {
        throw new BadRequestException('lat/lng must be numbers');
      }
      if (lat < -90 || lat > 90) throw new BadRequestException('lat must be between -90 and 90');
      if (lng < -180 || lng > 180) throw new BadRequestException('lng must be between -180 and 180');
      out.lat = lat;
      out.lng = lng;
    }
    return out;
  },
});
