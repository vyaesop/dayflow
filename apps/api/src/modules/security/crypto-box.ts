import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createCipheriv, createDecipheriv, createHash, hkdfSync, randomBytes } from 'node:crypto';
import type { Env } from '../../config/env';

/**
 * Authenticated encryption (AES-256-GCM) for secrets stored in the database:
 * SSO client ids/secrets and TOTP seeds.
 *
 * Key: APP_ENCRYPTION_KEY (base64/hex of 32 bytes, or any string ≥ 32
 * characters, which is hashed to 32 bytes). Without it the key is derived
 * from JWT_SECRET via HKDF so development works out of the box — production
 * logs a warning, since rotating JWT_SECRET would then make stored secrets
 * unreadable. APP_ENCRYPTION_KEY_PREVIOUS is tried for decryption so the key
 * can be rotated (re-saving a secret re-encrypts it under the new key).
 *
 * Format: `v1.<keyId>.<iv>.<tag>.<ciphertext>` (base64url parts), where keyId
 * names the key so the right one is picked on decrypt.
 */
export class CryptoBoxCore {
  private readonly keys: Array<{ id: string; key: Buffer }>;

  constructor(primary: Buffer, previous: Buffer[] = []) {
    this.keys = [primary, ...previous].map((key) => ({ id: keyId(key), key }));
  }

  encrypt(plaintext: string, aad = ''): string {
    const { id, key } = this.keys[0];
    const iv = randomBytes(12);
    const cipher = createCipheriv('aes-256-gcm', key, iv);
    if (aad) cipher.setAAD(Buffer.from(aad));
    const ct = Buffer.concat([cipher.update(plaintext, 'utf8'), cipher.final()]);
    const tag = cipher.getAuthTag();
    return ['v1', id, iv.toString('base64url'), tag.toString('base64url'), ct.toString('base64url')].join('.');
  }

  decrypt(sealed: string, aad = ''): string {
    const parts = sealed.split('.');
    if (parts.length !== 5 || parts[0] !== 'v1') throw new Error('Unrecognized ciphertext format');
    const [, id, ivText, tagText, ctText] = parts;
    const entry = this.keys.find((k) => k.id === id);
    if (!entry) throw new Error('Ciphertext was sealed with an unknown key');
    const decipher = createDecipheriv('aes-256-gcm', entry.key, Buffer.from(ivText, 'base64url'));
    if (aad) decipher.setAAD(Buffer.from(aad));
    decipher.setAuthTag(Buffer.from(tagText, 'base64url'));
    return Buffer.concat([decipher.update(Buffer.from(ctText, 'base64url')), decipher.final()]).toString('utf8');
  }
}

function keyId(key: Buffer): string {
  return createHash('sha256').update(key).digest('hex').slice(0, 8);
}

/** Accepts 32 raw bytes as base64 or hex; anything else of ≥ 32 chars is hashed to a key. */
export function parseKeyMaterial(raw: string): Buffer {
  const text = raw.trim();
  if (/^[0-9a-f]{64}$/i.test(text)) return Buffer.from(text, 'hex');
  const b64 = Buffer.from(text, 'base64');
  if (b64.length === 32 && /^[A-Za-z0-9+/_-]+=*$/.test(text)) return b64;
  if (text.length < 32) throw new Error('APP_ENCRYPTION_KEY must be 32 bytes (base64/hex) or at least 32 characters');
  return createHash('sha256').update(text).digest();
}

@Injectable()
export class CryptoBox extends CryptoBoxCore {
  constructor(config: ConfigService<Env, true>) {
    const configured = config.get('APP_ENCRYPTION_KEY', { infer: true });
    const previous = config.get('APP_ENCRYPTION_KEY_PREVIOUS', { infer: true });
    let primary: Buffer;
    if (configured) {
      primary = parseKeyMaterial(configured);
    } else {
      const secret = config.get('JWT_SECRET', { infer: true });
      primary = Buffer.from(hkdfSync('sha256', secret, 'dayflow', 'app-encryption-key', 32));
      if (config.get('NODE_ENV', { infer: true }) === 'production') {
        new Logger('CryptoBox').warn(
          'APP_ENCRYPTION_KEY is not set; secrets at rest are encrypted with a key derived from JWT_SECRET. Set a dedicated key.',
        );
      }
    }
    super(primary, previous ? [parseKeyMaterial(previous)] : []);
  }
}
