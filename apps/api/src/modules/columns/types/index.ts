import type { ColumnTypeDefinition } from '../column-type';
import { itemTypeType, sprintType } from './agile';
import { approvalType } from './approval';
import { checkboxType } from './checkbox';
import { connectBoardsType } from './connect-boards';
import { currencyType } from './currency';
import { dateType } from './date';
import { dependencyType } from './dependency';
import { dropdownType } from './dropdown';
import { emailType } from './email';
import { filesType } from './files';
import { formulaType } from './formula';
import { geoType } from './geo';
import { autoNumberType, creationLogType, itemIdType, lastUpdatedType } from './item-meta';
import { linkType } from './link';
import { locationType } from './location';
import { longTextType } from './long-text';
import { mirrorType } from './mirror';
import { numberType } from './number';
import { peopleType } from './people';
import { phoneType } from './phone';
import { progressType } from './progress';
import { ratingType } from './rating';
import { statusType } from './status';
import { tagsType } from './tags';
import { textType } from './text';
import { timeTrackingType } from './time-tracking';
import { timelineType } from './timeline';
import { voteType } from './vote';

/**
 * Every registered column type. Adding a type: one definition file here plus
 * one line below, and the `column_type` enum value (db/schema/enums.ts + a
 * migration). The registry refuses to start when the two disagree.
 */
export const COLUMN_TYPE_DEFINITIONS: readonly ColumnTypeDefinition[] = [
  statusType,
  peopleType,
  dateType,
  textType,
  numberType,
  tagsType,
  dropdownType,
  checkboxType,
  timelineType,
  voteType,
  locationType,
  linkType,
  longTextType,
  emailType,
  phoneType,
  filesType,
  ratingType,
  itemIdType,
  creationLogType,
  lastUpdatedType,
  autoNumberType,
  sprintType,
  itemTypeType,
  dependencyType,
  connectBoardsType,
  mirrorType,
  formulaType,
  timeTrackingType,
  progressType,
  approvalType,
  currencyType,
  geoType,
];
