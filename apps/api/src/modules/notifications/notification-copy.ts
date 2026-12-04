/** Human copy for a notification, shared by the email channel (pure & unit-testable). */
export interface NotificationCopy {
  subject: string;
  line: string;
}

interface CopyPayload {
  boardName?: string;
  itemName?: string;
  accountName?: string;
  snippet?: string;
  /** Automation notifications: the rendered message. */
  message?: string;
  url?: string;
  failures?: number;
  /** Approval notifications: requested | reminder | approved | rejected | withdrawn. */
  kind?: string;
  stepName?: string;
  comment?: string;
}

/**
 * Email copy in the recipient's language: Amharic (`am`) or English (every
 * other language for now). Nouns stay generic here ("item", "board") — the
 * organisation's terminology applies in the app, where these notifications open.
 */
export function describeNotification(
  type: string,
  actorName: string,
  payload: CopyPayload,
  language?: string | null,
): NotificationCopy | null {
  return language?.toLowerCase().startsWith('am') ? describeAm(type, actorName, payload) : describeEn(type, actorName, payload);
}

function describeEn(type: string, actorName: string, payload: CopyPayload): NotificationCopy | null {
  const actor = actorName || 'A teammate';
  const item = payload.itemName || 'an item';
  const board = payload.boardName ? ` in ${payload.boardName}` : '';

  switch (type) {
    case 'mention':
      return {
        subject: `${actor} mentioned you on ${item}`,
        line: `${actor} mentioned you on “${item}”${board}${payload.snippet ? `: “${payload.snippet}”` : '.'}`,
      };
    case 'reply':
      return {
        subject: `${actor} replied to your update`,
        line: `${actor} replied to your update on “${item}”${payload.snippet ? `: “${payload.snippet}”` : '.'}`,
      };
    case 'assigned':
      return {
        subject: `${actor} assigned you to ${item}`,
        line: `${actor} assigned you to “${item}”${board}.`,
      };
    case 'account_invite':
      return {
        subject: `${actor} invited you to ${payload.accountName ?? 'a team'}`,
        line: `${actor} invited you to join ${payload.accountName ?? 'a team'} on Dayflow.`,
      };
    case 'board_invite':
      return {
        subject: `${actor} added you to ${payload.boardName ?? 'a board'}`,
        line: `${actor} added you to the board “${payload.boardName ?? 'a board'}”.`,
      };
    case 'automation': {
      const message = payload.message || `Update on “${item}”`;
      return {
        subject: message.length > 80 ? `${message.slice(0, 77)}…` : message,
        line: `${message}${payload.boardName ? ` (automation on ${payload.boardName})` : ''}`,
      };
    }
    case 'approval': {
      const step = payload.stepName ? ` (${payload.stepName})` : '';
      switch (payload.kind) {
        case 'requested':
          return { subject: `Approval needed: ${item}`, line: `${actor} asks for your approval of “${item}”${step}${board}.` };
        case 'reminder':
          return { subject: `Reminder: approval overdue for ${item}`, line: `Your approval of “${item}”${step}${board} is overdue.` };
        case 'approved':
          return { subject: `Approved: ${item}`, line: `“${item}”${board} was approved.` };
        case 'rejected':
          return {
            subject: `Rejected: ${item}`,
            line: `${actor} rejected “${item}”${step}${board}${payload.comment ? `: “${payload.comment}”` : '.'}`,
          };
        default:
          return null;
      }
    }
    case 'board_duplicated':
      return payload.kind === 'failed'
        ? { subject: `Copying ${payload.boardName ?? 'a board'} failed`, line: `The copy “${payload.boardName ?? 'a board'}” could not be made. Try again, or contact support if it keeps failing.` }
        : { subject: `Your copy ${payload.boardName ?? 'of a board'} is ready`, line: `The board copy “${payload.boardName ?? ''}” is ready.` };
    case 'webhook_disabled':
      return {
        subject: 'A Dayflow webhook was turned off',
        line: `Your webhook to ${payload.url ?? 'an endpoint'} was disabled after ${payload.failures ?? 'repeated'} failed deliveries in a row. Fix the endpoint, then re-enable it.`,
      };
    default:
      // Unknown types stay in-app only rather than sending a confusing email.
      return null;
  }
}

/** Amharic copy. Names are quoted and never take suffixes (they are the user's own words). */
function describeAm(type: string, actorName: string, payload: CopyPayload): NotificationCopy | null {
  const actor = actorName || 'የሥራ ባልደረባዎ';
  const item = payload.itemName || 'አንድ ንጥል';
  const board = payload.boardName ? ` (${payload.boardName} ሰሌዳ)` : '';
  const quoted = (text: string | undefined) => (text ? `፦ “${text}”` : '።');

  switch (type) {
    case 'mention':
      return { subject: `${actor} “${item}” ላይ ጠቅሰውዎታል`, line: `${actor} “${item}”${board} ላይ ጠቅሰውዎታል${quoted(payload.snippet)}` };
    case 'reply':
      return { subject: `${actor} ለዝማኔዎ ምላሽ ሰጥተዋል`, line: `${actor} “${item}” ላይ ለጻፉት ዝማኔ ምላሽ ሰጥተዋል${quoted(payload.snippet)}` };
    case 'assigned':
      return { subject: `${actor} “${item}” ላይ መድበውዎታል`, line: `${actor} “${item}”${board} ላይ መድበውዎታል።` };
    case 'account_invite': {
      const account = payload.accountName ?? 'አንድ ቡድን';
      return { subject: `${actor} ወደ “${account}” ጋብዘውዎታል`, line: `${actor} በDayflow ላይ “${account}” እንዲቀላቀሉ ጋብዘውዎታል።` };
    }
    case 'board_invite': {
      const name = payload.boardName ?? 'አንድ ሰሌዳ';
      return { subject: `${actor} ወደ “${name}” አክለውዎታል`, line: `${actor} ወደ “${name}” ሰሌዳ አክለውዎታል።` };
    }
    case 'automation': {
      const message = payload.message || `በ“${item}” ላይ ዝማኔ`;
      return {
        subject: message.length > 80 ? `${message.slice(0, 77)}…` : message,
        line: `${message}${payload.boardName ? ` (የ${payload.boardName} አውቶሜሽን)` : ''}`,
      };
    }
    case 'approval': {
      const step = payload.stepName ? ` (${payload.stepName})` : '';
      switch (payload.kind) {
        case 'requested':
          return { subject: `ይሁንታ ያስፈልጋል፦ ${item}`, line: `${actor} ለ“${item}”${step}${board} ይሁንታዎን ጠይቀዋል።` };
        case 'reminder':
          return { subject: `ማስታወሻ፦ የ“${item}” ይሁንታ ጊዜው አልፏል`, line: `ለ“${item}”${step}${board} የሚጠበቀው ይሁንታዎ ጊዜው አልፏል።` };
        case 'approved':
          return { subject: `ጸድቋል፦ ${item}`, line: `“${item}”${board} ጸድቋል።` };
        case 'rejected':
          return { subject: `ውድቅ ተደርጓል፦ ${item}`, line: `${actor} “${item}”${step}${board} ውድቅ አድርገዋል${quoted(payload.comment)}` };
        default:
          return null;
      }
    }
    case 'webhook_disabled': {
      const times = payload.failures ? `በተከታታይ ${payload.failures} ጊዜ` : 'በተደጋጋሚ';
      return {
        subject: 'የDayflow ዌብሁክ ተሰናክሏል',
        line: `ወደ ${payload.url ?? 'አንድ መድረሻ'} የሚላከው ዌብሁክዎ ${times} ማድረስ ስላልተቻለ ተሰናክሏል። መድረሻውን አስተካክለው እንደገና ያንቁት።`,
      };
    }
    default:
      return null;
  }
}
