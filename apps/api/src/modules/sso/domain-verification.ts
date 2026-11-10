import { domainToASCII } from 'node:url';

/**
 * DNS TXT domain verification. To prove control of `acme.com`, an admin
 * publishes
 *
 *   _dayflow-verification.acme.com.  TXT  "dayflow-domain-verification=<token>"
 *
 * Only a verified domain routes logins to the account's IdP, and only one
 * account can hold a verified claim on a domain.
 */

export const TXT_PREFIX = 'dayflow-domain-verification=';
export const TXT_LABEL = '_dayflow-verification';

const LABEL = /^(?!-)[a-z0-9-]{1,63}(?<!-)$/;

/** Lowercases, strips a trailing dot, converts IDNs to punycode; null when not a registrable-looking domain. */
export function normalizeDomain(input: string): string | null {
  const trimmed = input.trim().toLowerCase().replace(/\.$/, '');
  if (!trimmed || trimmed.length > 253) return null;
  const ascii = domainToASCII(trimmed);
  if (!ascii) return null;
  const labels = ascii.split('.');
  if (labels.length < 2) return null;
  if (!labels.every((l) => LABEL.test(l))) return null;
  // The TLD must not be all-numeric (that would be an IP address).
  if (/^\d+$/.test(labels[labels.length - 1])) return null;
  return ascii;
}

export function txtRecordName(domain: string): string {
  return `${TXT_LABEL}.${domain}`;
}

export function txtRecordValue(token: string): string {
  return `${TXT_PREFIX}${token}`;
}

/**
 * True when any TXT record (each given as its character-string chunks, as
 * `dns.resolveTxt` returns them) carries exactly our token. Chunks are
 * concatenated (long records are split at 255 bytes), surrounding quotes and
 * whitespace are ignored, the prefix is case-insensitive and the token is not.
 */
export function recordsContainToken(records: string[][], token: string): boolean {
  return records.some((chunks) => {
    const value = chunks.join('').trim().replace(/^"|"$/g, '').trim();
    if (value.slice(0, TXT_PREFIX.length).toLowerCase() !== TXT_PREFIX) return false;
    return value.slice(TXT_PREFIX.length).trim() === token;
  });
}

/** Domain part of an email address, normalized; null when malformed. */
export function emailDomain(email: string): string | null {
  const at = email.lastIndexOf('@');
  if (at < 1) return null;
  return normalizeDomain(email.slice(at + 1));
}
